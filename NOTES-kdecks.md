# Kiln Stack decks (piece 2): notes for CLAUDE.md

## Paragraph for CLAUDE.md (Layout, after the Saltflats entries)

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
    Skyline towers' lobbies); rooftop plant, tanks, masts, signs; neon blade signs.
  - `kiln_sky.gd` - the Skyline: the boulevard loop on the perimeter lines (u = +-96, v = +-48: 2+2 lanes of 3 m either
    side of a 2 m planted median with small trees and double-armed lamps), the spine v = 0 and cross street u = 0
    (2+2 of 3.5 m), garden walks on u = +-48 (no cars: trees, benches, bollards, a small fountain), glass towers 60-160 m
    (curtain wall, braced glass, fins; up to three tiers with lit bands; the two tallest carry a landing pad, the rest a
    mast), two gardens (`GARDENS`: lawns, trees, fountain), downlights and beams under it over the Midline's streets.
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

## Camera spots (world; local (u, v) via plan.kiln_world)

- Midline main street (v = 0) looking west from the east end: EYE (315.0, 15.6, -500.0) (local (185, 3)), AT local (60, 3).
- Skyline boulevard (loop, v = 48 side): EYE local (-85, 31.6, 45.5), AT local (40, 34, 45.5).
- Light well (-2, 1) from its north street: EYE local (-72, 18, 97), AT local (-72, 2, 68).
- Under the Midline on the Sump street u = -48: EYE local (-45, 1.7, 110), AT local (-45, 8, -20).
- High oblique of the stack: EYE local (260, 130, 320), AT local (0, 20, 0).
- Sump helix west's top mouth onto v = 0: EYE local (-172, 18, -6), AT local (-178.5, 8, 22).
- West garden and its fountain: EYE local (-30, 32.4, 55), AT local (-24, 31, 24).
- On foot: `LOWLIGHT_CAM` with the world point of local (0, 14.1, 96) stands on a Midline street; (0, 30.1, 0) on the
  Skyline's central crossing. A car on the decks: `LOWLIGHT_ALT=14.3` / `30.3` with a CAM over a deck street.
- Inside a helix: /home/claude/kdtests/eye_route.sh OUT "kiln sky helix east" S ACROSS (a driver's eye from lane_pose).

## Tests (outside the repo, /home/claude/kdtests)

- decks.gd (headless -s): every deck street lane ray at 0.6 m (368 rays), lowest vertex under the Midline (>= 12.5),
  nothing in a carriageway's CLEAR on either level, query spot checks, the lifts. Prints DECKS OK.
- drive.gd (headless --fixed-fps 60 -s, TRIP=helix|north): autopilot up a Sump helix, along the Midline, up a Skyline
  helix onto the Skyline; then a car set down on each deck must stay there 3 s. Prints DRIVE OK.
- /home/claude/hwtests/check.gd covers the helices (grades, turn-to-turn gaps, launch speed). ends.gd prints each
  helix's end heights.
- eye.sh / eye_route.sh / w.py (local -> world) for pictures.

## How to add

- A deck block: plan.gd's MID_R / SKY_R decide; a light well: plan.KILN_WELLS. The railings, slabs and streets follow.
- A Midline building type: a branch in kiln_deck_build.gd `build` (record its footprint in `d.buildings`).
- A Skyline garden instead of a tower: add the block to kiln_sky.gd GARDENS.
- A lift: an entry in kiln_decks.gd LIFTS (low and high local points with facings).
- A helix: an entry in kiln_routes.gd HELICES (block, frame, levels, quarters); kiln_decks.gd finds its mouths and
  kiln_deck_helix.gd builds its core and posts. Run check.gd for the gaps between turns and the grade.
