# The Saltflats: notes for CLAUDE.md

Paragraph for CLAUDE.md's Layout (after `scripts/heights.gd`):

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
  street through each plan.PORTALS point (`PORTAL_STREETS`; north and south end at barriers on the seawall:
  bridgeheads for pieces 2 and 3). Markings (edge lines, dashed lanes, double amber centre) stop at junctions; sodium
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
- `scripts/expansion/flats_tex.gd` - the Saltflats' 512 px textures (`yard` concrete hardstanding, `corrugated`
  sheet, `tank` plate), painted on textures_hd.gd's kit and cached in user://texcache/flats/ (keyed on this script
  and textures_hd.gd); `LOWLIGHT_TEX=64` gives plain stand-ins.
- Phone MAP (phone.gd): everything is kept in world metres and drawn through `_to_map` with the window `_view`
  (clipped to the map: `_map_line`, `_clip`, `Geometry2D.intersect_polygons`). The window is the old home window
  while the player and the chosen place are in it; otherwise it widens (eased) to hold both, and the whole of any
  district (`map_bounds`) either stands in. Districts add `map_shapes` (polygons, lines, labels) and `map_marks`
  (destinations: FLATS STRAIGHT, PERIMETER LOOP, KNOT SUMP, EAST QUAY). The destination list scrolls with the
  focus. The scale bar switches to 500 m when 100 m is under 24 pixels.

Camera spots (Testing without a screen):
The Saltflats: loop corners centred on (856, ±176) and (584, ±176) at radius 130 (the SE apex is about (948, 268));
`LOWLIGHT_CAM="981,1.5,150,0" LOWLIGHT_LOOK="955,250"` is a driver's eye into the SE corner,
`LOWLIGHT_CAM="725,1.5,-280,0" LOWLIGHT_LOOK="725,100"` looks down the Flats Straight; the Knot Sump lanes run along
x = 555 and z = 42 (`LOWLIGHT_CAM="555,1.7,62,0" LOWLIGHT_LOOK="556,-20"`); tank farm round (900, -220); cranes at
x 999-1015, z -160, -75, 100, 175; drops at (1007, 34) and (591, 96), terminal (729, -60). A free camera for pictures
(no player body in the frame): /home/claude/fltests2/shot.gd (EYE, AT, OUT). Headless checks:
/home/claude/fltests2/land.gd (`--fixed-fps 60 -s`: land grid, lane obstacle rays, summons, a 1.3 km lap of the
loop).

How to add to it: a road is an entry in `GRID_ROADS` or `PORTAL_STREETS` (the ground, kerbs, markings, lamps and
junction fillets follow from the field); a use is a rectangle in flats_props.gd `ZONES` and a branch in `build`;
a one-off structure gets its own RNG from `_own(position)` and a footprint test with `_ok`.

Not done / for later pieces: ground floors (groundfloor.gd dresses the island's chunks before the Saltflats are
built, so the sheds have none); the highway's ramp feet land on or beside the Saltflats' roads at the portals and
the "flats west" street merges into the loop's south-west corner; the north and south streets stop at barriers until
pieces 2 and 3 open the seawall (the invisible wall is continuous: they need to leave a gap there).
