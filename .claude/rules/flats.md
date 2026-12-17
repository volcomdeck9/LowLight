---
paths:
  - "scripts/expansion/saltflats.gd"
  - "scripts/expansion/flats_props.gd"
  - "scripts/expansion/flats_hangar.gd"
  - "scripts/expansion/flats_tex.gd"
  - "scripts/flats_crowd.gd"
---
# The Saltflats

Moved from CLAUDE.md on 16 Dec 2026 (word for word, then corrected that day where it contradicted the code).
Claude Code loads this file when Claude reads or edits a file under `paths` above; the index in CLAUDE.md says
what is where.

- `scripts/expansion/saltflats.gd` - the Saltflats (expansion piece 1): flat reclaimed industrial land east of the
  harbour, ground at y = 0 inside plan.gd's squircle (centre (720, 0), half 300 x 340), ringed by a concrete seawall
  (parapet 1 m, a low quay edge with bollards on the east side, an invisible 6 m wall above it). Roads are centreline
  polylines (`roads`), 20 m wide: 2+2 lanes of 3.5 m (`CARRIAGE` 7 m half width) and a raised kerb strip
  (`KERB` 10 m half width). One smoothed distance field over all of them (`field(p)`, a smooth union with `FILLET`,
  so junction kerbs come out rounded) cuts each 4 m cell of the land into carriageway (island "road", y 0), kerb strip
  ("paving", y 0.12) and yard (`fl_yard`, y 0.04) with kerb faces along the cuts: no surface lies on another, so
  nothing z-fights, and vfx.gd's wet streets pick up the road and paving by texture. The network: the PERIMETER
  LOOP (a rounded rectangle 34 m in from the seawall, corners of radius `LOOP_R` 130 m on the centreline: built for
  long drifts), the FLATS STRAIGHT (x = 720, 612 m, loop to loop), superblock roads (`GRID_ROADS`: x = 600 south of
  z = -120, x = 840, z = -120, z = 120 west of the Straight; the 480/960 and ±240 lines are left out because they
  would run 26-66 m beside the loop, and x = 600 north of -120 because the north spur comes down over it), and a
  street through each plan.PORTALS point (`PORTAL_STREETS`; north and south ended at barriers on the seawall:
  bridgeheads for pieces 2 and 3; both run on through it now, so there are none). Markings (edge lines, dashed lanes, double amber centre) stop at junctions; sodium
  lamps every 46 m alternating sides (half as many, dimmer, in the Sump), none where a highway deck passes under 13 m.
  Collision: per 120 m area (`AREA`, the superblock pitch), one StaticBody3D with run-length ground boxes, the wall,
  lamp posts and every solid prop. Batches per material per area per visibility tier (`FAR` always drawn, `MID`
  700 m, `NEAR` 380 m; no fade, since the custom shader would need an alpha pass for it). Materials outside the Sump
  get a brighter `AMBIENT` (open land, few lamps), the Sump keeps the city's. Two drop points (SALTFLATS QUAY,
  KNOT SUMP) and a terminal (FLATS TERMINAL, by the Straight at z = -60). Own RNG (`SEED` 90217); it draws nothing
  from the world's, the island's or the stalls'. Queries (outlands.gd's interface): `land_at` (0 inside, NAN
  outside), `deck_at` (NAN: no decks), `covers`, `safe_at`, and its own `field`, `other`, `on_road`, `edge` (metres
  outside the seawall line), `summon_spot` (world.gd's `summon_vehicle` asks it when the player is on the
  Saltflats: the right-hand outside lane of the nearest road, clear of junctions, cars and low decks), `map_shapes`,
  `map_bounds`, `map_marks`. `LOWLIGHT_FLATS_STATS=1` prints build time, triangles per tier and structure counts.
  Piece 2: `PORTAL_STREETS` "flats north" now runs from (600, -306) to (600, -345), out through the seawall; its bridgehead
  barriers and lamp are gone. (`_bridgeheads` builds them only for "flats south" with no road deck at its end; since
  piece 3 one is there, so no barriers are built.) `_seawall` leaves out every wall segment (parapet,
  outer face, invisible wall, lamp-dot) where a road deck lower than 4 m crosses it (`w.roads.deck_height`, reach
  0.8 m): the causeway's opening, about 16 m. There the ground's collision runs on to the wall's outer face under the
  deck (`_low_deck`; it stopped up to 4 m short and left a 0.7 m hole in the causeway's west lane).
- `scripts/expansion/flats_props.gd` - the Saltflats' buildings, in zones of use (`ZONES`, rectangles of land
  between the roads): sheds and warehouses in rows with service yards between (loading docks with plinth, roller
  shutters, canopy and lamps; flat, sawtooth or gabled roofs; now and then a lit sign on the roof), the tank farm
  (NE: 19 tanks with ladders, cages, handrails, pipe runs, fence, floodlight masts), container stacks (east), four
  gantry cranes on the east quay (`CRANES`), a datacentre (two halls, rooftop chillers), the power plant (turbine
  hall, three chimneys with red and white bands and red lights, pipe bridge, transformer yard), fenced yards and long
  empty stretches, and the Knot Sump inside plan.KNOT_R round the Knot: corrugated shacks on a jittered 7 m grid in
  clusters (`FastNoiseLite`), two high in places with ladders, tin roofs, tarp lean-tos, laundry over the lanes,
  braziers (orange, dim), puddles, and a scrap market of stall-kit stalls and heaps along z = 120 (stalls.gd drawn
  into the district's batches by lending it `island.sink` and the district's RNG; its lights are thinned to a third).
  A structure goes up only where `_ok` finds its footprint clear: off roads and kerbs, inside the seawall, out of the
  Knot's circle (Sump excepted), clear of `roads.pylon_spots()` (used when the highway has it) and of decks lower
  than the structure. Each structure takes its details from an RNG seeded from its position, and the layout draws
  its numbers whether a structure is built or not, so one left out (a new pylon) moves nothing else. Static helpers
  any flats script can draw with: `box`, `part`, `post`, `cyl`, `beam`, `pipe`, `sheet`, `panel`.
- `scripts/expansion/flats_hangar.gd` - HANGAR 07, the HARROW's hangar (4 Dec 2026; the user: "put it in a large hangar on
  the salt flats"): an arched corrugated hangar on the open yard east of the Flats Straight (back wall x = BACK 790, door
  at x 764 facing the Straight, 30 m wide round z = 40, walls 7.5 m, arch to 12.5 m, door 25 x 9.5 m), four sliding leaves
  parked on a track past the walls, a lit lintel and "07" in lit bars on the gable; inside ribs and ties, four hung
  floodlights (district light pool), a landing ring and lead-in line, a workshop run on the south wall, racks of crates
  on the north wall, a fuel bowser, a tow tractor and a glazed office mezzanine with stairs. Drawn by saltflats.gd `build`
  after the props (the yard there was empty) into the district's batches, collision and lights with flats_props.gd's
  helpers; no random numbers. Returns saltflats.gd `hangar` (spot, yaw, warp, centre, door, floor): world.gd parks the
  HARROW on `spot`, `indoors` reads `floor` (no rain inside), the phone's MAP lists HANGAR 07 (saltflats.gd
  `map_marks`), CHEATS WARP TO HANGAR (phone.gd `_warp_hangar`, on foot) stands him beside it. Checked: the HARROW
  rests on the floor and flies out of the door in HOVER at 7 m with room to spare.
- `scripts/expansion/flats_tex.gd` - the Saltflats' 512 px textures (`yard` concrete hardstanding, `corrugated`
  sheet, `tank` plate), painted on textures_hd.gd's kit and cached in user://texcache/flats/ (keyed on this script
  and textures_hd.gd); `LOWLIGHT_TEX=64` gives plain stand-ins.
