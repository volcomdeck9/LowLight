---
paths:
  - "scripts/expansion/south_routes.gd"
  - "scripts/expansion/southshore.gd"
  - "scripts/expansion/southshore_props.gd"
  - "scripts/expansion/southshore_tex.gd"
  - "scripts/expansion/downs.gd"
  - "scripts/expansion/downs_props.gd"
  - "scripts/south_crowd.gd"
---
# Southshore, the Downs, the south arterial and spur

Moved from CLAUDE.md on 16 Dec 2026 (word for word, then corrected that day where it contradicted the code).
Claude Code loads this file when Claude reads or edits a file under `paths` above; the index in CLAUDE.md says
what is where.

- Piece 3 (1 Dec 2026): SOUTHSHORE, THE DOWNS, THE SOUTH ARTERIAL and THE SOUTH SPUR. Decisions: plan.gd's old
  footprints (a strip at z ~490 and the Downs at (-520, 430)) lay on four of boats.gd's loops (both SKIMMERs, the
  BARGEHAND, a WARDEN), which a route leaves out when land or a column comes near, so the town moved south of the
  BARGEHAND's loop (north coast z ~726) and the Downs went behind it (south), not west; the highways keep every column
  out of the loops (`clear_of`) and span them. All seven boats still run (land.gd prints "boats: 7 of 7").
  - `scripts/expansion/south_routes.gd` - the routes (roads.gd `all()` appends `routes()` last):
    "south spur" (3+3, 25 m; as first built: since 4 Dec it starts at SPUR_J, below) diverged from the ring's SW corner going south-east on its outer edge (the side the
    anticlockwise lanes use, so right-hand traffic takes it; run 60 m ending at SPUR_START), a right sweep of about
    141 m round to south, straight south on x = -200 at 14 (the corridor between the SKIMMER's west tip and the
    WARDEN's east tip), down at 4.4% onto the west headland, narrowing to 16 m, to "southshore west" (-200, 0, 640).
    "south arterial" (3+3, 25 m; 16 m at both ends) carries the arterial on from "flats south" (690, 0, 300): level
    under the Saltflats' street and out through the seawall at z 340 (saltflats.gd's `_seawall` opens itself), up
    (8.5%) to 14 by z 512, level to z 705 (the BARGEHAND's 11 m mast passes under at z ~687), down (8.9%) over the
    town to "southshore east" (690, 0, 885) at its back edge. A cable-stayed tower at z 556 (`towers`) carries the
    two 75 m spans over the SKIMMER's and the BARGEHAND's loops. `boat_clearance(points)` reads boats.gd ROUTES and
    KINDS (load(), not edited) and returns a circle per boat sample point near the route (room + column + 1 m).
    Since 4 Dec the spur starts at SPUR_J (z 400 on x = -200) and runs straight down (6.5%) to the headland; "south spur off"
    (from the ring's south-eastbound outer carriageway at the SW corner, a right turn down x = -206.25) and "south spur on"
    (north from the spur's eastern half, a right turn east, merging along the ring's south side) meet it there; southshore.gd
    LOW_DECK 5.6 opens its coast walls under it (it crosses the coast at about 4.4 m, through the invisible wall's 5 m top).
    `THROUGH` [["south spur"]] (the Downs road has no traffic) was its own traffic chain; since the 4 Dec traffic rewrite
    nothing reads it or highways.gd `THROUGH`: traffic.gd runs one network over `TRAFFIC` (traffic.md).
  - roads.gd options added (old routes untouched): `clear_of` ([Vector2, radius]: a bent with a leg inside one is left
    out), `terrain` (`grade(terrain, key)` grades only the "ground" routes whose `terrain` is key; the Heights call it
    with "", the Downs with "downs"), `open_ends` (a ground route's graded runs are stamped with no round caps:
    terrain.gd `stamp(..., open_ends)` leaves the ground past the planes square to a line's two ends alone; off by
    default, so the Heights do not move).
    "downs road" is appended to `routes()` from downs.gd `road()` (see below).
  - saltflats.gd: `PORTAL_STREETS` "flats south" now runs to z 347 through the seawall; `_bridgeheads` leaves a street
    open when a road deck carries on from its end (so no barriers there now).
  - `scripts/expansion/southshore.gd` - the town (outlands district): flat ground at y 0 in plan.SS_LAND (a polygon;
    `edge` is metres outside it, exact within BOUND of the coast via a segment hash; `inland_edge` tells the back edge
    against the Downs, which has no wall). Streets are centreline polylines cut out of one smoothed field like the
    Saltflats': the SEAFRONT LOOP (closed: the PROMENADE along z = 768 facing the city, the harbour road x = 840, the
    back road z = 905, the west road x = -200, corners of 40-60 m), the spur's street, the middle street z = 838 (x -200
    to 600), cross streets at CROSS_X, the gate streets on x = 300 and 690 to the Downs' edge (z 927). Ground per 4 m
    cell: road, paving kerb strip, `ss_lot`; on the beach side of the promenade (`beach`) a timber boardwalk (`ss_planks`,
    0.3 up, WALK 6 m) and sand (`ss_sand`), whose coast has no wall but a sand apron down under the sea. Seawall with
    parapet, a low quay edge east of HARBOUR_X, invisible 6 m wall everywhere but the back edge. Lamps: sodium every
    42 m alternating sides; on the promenade cold white double lamps on the boardwalk every 28 m (`_prom_lamp`). Drops
    HARBOUR STEPS and PROMENADE, terminal SOUTHSHORE TERMINAL (back road). Batches per 120 m square per tier (FAR, MID
    700 m, NEAR 380 m), AMBIENT a little brighter than the city's. Own RNG (SEED 51207). Queries as the Saltflats'
    (land_at, deck_at NAN, covers, safe_at, on_road, field, other, summon_spot, map_shapes, map_bounds, map_marks:
    SOUTHSHORE PROMENADE, SOUTHSHORE HARBOUR, LIGHTHOUSE, SOUTHSHORE BACK ROAD). `LOWLIGHT_SOUTH_STATS=1` prints
    build time, triangles, lamps and structures; `=2` also every plot left out and why.
    Ground collision (road audit round 2): runs of 4 m cells across the whole town, cut only at the 120 m area lines,
    rows with the same span stacked into one box (51 boxes, was 600 row strips whose seams snagged a car running
    along the back road); the ground covered is unchanged.
    The boardwalk (road audit round 4): its own collision at Y_WALK (`_walk_solid`, `walk_faces`: one trimesh per
    area from the same plank polygons, and along its kerb-strip and sand edges a slope WALK_RAMP 0.6 m wide down to
    0, because a 0.35 m capsule cannot step 0.3 m); on foot he no longer stands in the planks. Ground boxes unchanged.
  - `scripts/expansion/southshore_props.gd` - its buildings, by block use (`_blocks` from the street lines): seafront
    hotels (6-9 storeys, Hotel / Deco stone / Brutalist faces, canopy, blade sign, a lightbox on the roof facing the sea,
    balconies) and arcades (lightbox band over a lit glass front, canopy); town tenements (fire escapes, AC units) and
    small shops; the poor edge round the arterial's descent (low patchwork blocks, corrugated sheds, braziers);
    harbour net sheds; cottages on the headland and the west strip. Ground floors are bays of groundfloor.gd's
    "gf_fronts" atlas (`_fronts`; groundfloor.gd itself only dresses the island, and is not called). Beach huts in
    rows of five, lifeguard towers, groynes; three finger piers on piles (PIERS, PIER_END); the lighthouse on its mole
    (LIGHTHOUSE: banded tower, gallery, lit lantern, island-pool light). Per-structure RNG from position (`_own`);
    `_ok` (off streets with the junction fillets, inside the coast, clear of columns, lamps, low decks).
  - `scripts/expansion/southshore_tex.gd` - 512 px painters cached in user://texcache/south/: sand, planks, render,
    boards, turf, and for the Downs chalk (cliff faces and cuttings: beds, flint bands, rain runs), shingle, flint
    (knapped flint in lime mortar with brick lacing courses) and slate (roof courses). (`ss_lot` and `ss_corrugated`
    reuse flats_tex.gd's yard and corrugated.)
    Round 3 (3 Dec 2026, south-tex: the last 32 px `Tex.noise` stand-ins on visible surfaces): timber (silvered, grain
    along u, checks, knots, rusted nail holes, lichen: ss_timber, dn_timber), railsteel (salt-dulled galvanising, rust
    pits: ss_rail, dn_steel), iron (black paint chipped to rust, rope wear, salt crust: ss_bollard), glass (a dirty pane
    stretched over the window: ss_glass, dn_glass), litpane (self-lit, emission 1: warm room, net curtain, curtains:
    dn_window), whitepaint (dn_white, ss_paint_white), redpaint (salt-bleached oxide red on render: ss_paint_red, the
    lighthouse bands and lifeguard roofs), bark, hay (dn_bark, dn_hay). ss_amber and dn_dark are their old noise through
    `Hd.gritted` (plastic / metal). The old noise is still painted from the district's `rng` and dropped, so no later
    draw moves (layout dump identical but the bobbing marina boats). Still flat on purpose: the self-lit lamps and glows
    (ss_sodium, ss_cold, ss_lens, ss_lit, dn_lit, dn_red, dn_amber, dn_cyan). Changing this script repaints all 29
    painters once (the cache stamp is the whole file).
  - `scripts/expansion/downs.gd` - THE DOWNS (2 Dec 2026), outlands district after Southshore: rolling chalk downland
    between the town's back edge (plan.SS_BACK, z 925) and the south sea, x 118..879, on a terrain.gd heightfield over
    plan.DOWNS_ORIGIN / DOWNS_SIZE (4 m cells). Ground: `hills` (static: sums of sines, no noise, 0 at the town's edge
    rising over 125 m to 15-38 m, the SUMMIT bump at (505, 1012), the COMBE: a dry valley along x ~612 from z 1010 down
    to a shingle cove, `combe_mask`) cut by `coast_limit` (`coast_s` south: chalk cliffs; `coast_w` / `coast_e`: steep
    chalk banks). Materials per triangle (`_look`): dn_shingle at the waterline, dn_chalk on steep faces, dn_gravel on
    graded pads and the track, dn_turf elsewhere. The grid rows under the town (z <= SS_BACK) are flat at 0 and hidden
    (`_flatten_town_side`): the town draws its own ground there and its collision stops a metre short of the edge.
    THE DOWNS ROAD (`road()`, static, listed by south_routes.gd `routes()`): a roads.gd "ground" route, `terrain`
    "downs" (graded by `roads.grade(terrain, "downs")` in `plan`), 12 m, two lanes of 3.6 m and a double centre line,
    lane_w 3.75 with a 0.5 m median (edge lines 4 m out), roads.gd lamps every 30 m and the reflective barrier stripe
    (neon 1) like the highways, no bank (the ground under a graded road is flat across). Barriers (0.9 m) only within CLIFF_NEAR
    (34 m) of the coast and over the combe; elsewhere `gaps` (every 8 m of the line) leave the verges open grass, and
    there is always a gap at the lookout track's mouth. Its line (`plan_points`: lines and arcs, ARC_STEP 9 m): out of
    the "downs west gate" (300, 925) south, a 120 m right-hand sweep, the WEST HAIRPIN (left, WEST_R 34), the ridge
    above the cliffs in fast bends through RIDGE, over the combe on a viaduct (the one raised stretch, about s 525-580,
    pylons every 24 m), the EAST HAIRPIN (left, EAST_R 36), west along z 1016, a 70 m right-hander down to the
    "downs east gate" (690, 925), where the south arterial comes down (the town's gate streets run to z 927). 1,032 m.
    Heights: each control point takes `raw_height` (combe left out), then passes hold every stretch to GRADE (8%), then
    SMOOTH (40) three-point passes round the crests and dips (not within SMOOTH_KEEP 80 m of the combe on the ridge: the
    viaduct and its approaches keep their heights) and the grade passes run once more (worst crest launch 66.8 m/s, was
    52.5 at the east hairpin); the
    first and last LEVEL (3) points are at 0, so it meets the gate streets flush and level. `_natural` eases the
    ground to the road's level within FLAT + BLEND (6 + 34 m) of its edge (cut or fill), never above it within FLAT + 4,
    and not in the combe, so the road lies on the land everywhere but the viaduct. `open_ends` (roads.gd, new): its
    graded runs are stamped with no round caps, so no level shelf pokes up beside the viaduct's first span.
    Places: the LOOKOUT (a gravel track at 9% at most from the ridge road, TRACK_FROM, up to a round pad PAD_R 16 on
    the summit: the one dead end, a turnaround), the HALFWAY HOUSE forecourt (a pad FORECOURT 17 beside the road's east
    edge nearest HOUSE_AT, its rim 1 m off it), a flat for each cottage. Drops DOWNS LOOKOUT and HALFWAY HOUSE,
    terminal DOWNS TERMINAL (by the diner's door). MAP: land, the high ground, the road and track, THE DOWNS; marks
    DOWNS ROAD, DOWNS LOOKOUT, HALFWAY HOUSE, COMBE VIADUCT. Own RNG (SEED 61873) for materials; structures from
    position. Queries: land_at, deck_at (NAN), covers (z > SS_BACK), safe_at (slope < 0.35), summon_spot (a lane of
    the Downs road ahead), `road_near(p)` ([distance, road height, half, section] within NEAR_R), `ground_y(x, z)` (not `ground`: kiln_crowd.gd looks for a district with a `ground` property), map_shapes /
    map_bounds / map_marks. `_process` turns the turbines' rotors. `LOWLIGHT_DOWNS_STATS=1` prints build time,
    triangles, the raised stretches and structure counts.
  - `scripts/expansion/downs_props.gd` - its structures, drawn with flats_props.gd's helpers into downs.gd's batches:
    cottages (COTTAGES: metres along the road, side, setback; flint or render walls, slate roof, chimney, lit windows,
    a garden wall, one lamp; `cottage_spots` is static, downs.gd stamps their flats from it), the HALFWAY HOUSE (diner
    with a glazed front under a lit band and canopy, rooftop plant, a fuel canopy over two pumps, a roadside sign on
    two posts with the name in sign_paint.gd capitals over invented script), the lookout (flint wall round the north
    half facing the city, benches, coin viewer, lamp, board), five wind turbines (TURBINES; tower, nacelle, a rotor
    of three blades as its own mesh that turns; one left out within 34 m of the road), flint field walls (WALLS,
    broken at the road, the track and pads; solid), chevron boards on the outside of every bend under CHEVRON_R 75 m
    (back to back: the mirrored back points the other way into the bend), marker posts with amber reflectors every
    POST_EVERY 48 m; roadside flint walls or post-and-rail fences VERGE (7 m) past the road's edge wherever it has no
    barrier (solid walls; a five-bar gate now and then, by hash), cat's-eyes (amber centre, white edges, every 9 m),
    sodium lamps (solid posts) round the outside of both hairpins, at the track's mouth and inside both gates, a power
    line of lattice pylons with three sagging wires (POWER, POWER_STEP 96 m), the farm (FARM, a FARM_R pad: barn, silo,
    lean-to, yard lamp, fence) and the roadhouse's 14 m pole sign. Everything else keeps out of `keep`.
    `_look` takes the triangle's centroid (terrain.gd passes it to a `choose` with four arguments): shingle only where
    the coast holds the ground down, so the low turf by the town is not beach.
  - Round 2 (2 Dec 2026, branch downs-2; the user: the new area must not read empty, driving through it is the point):
    terrain.gd `build(world, looks, choose, split)`: an opt-in `split` Callable (vertex indices, corners) -> [[key,
    polygon], ...] cuts each grid triangle into convex pieces with their own material (`_pieces`; `Terrain.cut(poly,
    values)` cuts a convex polygon by a field), so material edges follow smooth lines instead of the 4 m grid; a look
    may carry `rot` (texture turned about the vertical) and `tile`. The Heights pass no `split` and do not change.
    downs.gd `_split` (fields worked out once per vertex in `_ground_fields`): shingle (low ground the sea holds down),
    chalk only where the coast cuts the land (`_inland` above `coast_limit`: the cliffs and banks; the combe's sides
    and road cuttings are turf now), the yards (`pads`: [centre, radius, key]: dn_gravel lookout and cottages,
    dn_yard concrete forecourt, dn_dirt farm, byre, Dutch barn) and the track, each with a worn rim (dn_worn, WORN
    2.6 m), then FARMLAND (`farm_field(p)` > 0: off the road and FARM_VERGE, the combe, the summit's rough grass (a
    wobbly ellipse), the cliff tops, the town strip, every pad and the track) cut on the FIELD lattice (FIELD_ROT,
    rows FIELD_ROW, fields FIELD_COL, all hashes of FIELD_SEED: `field_rows`, `field_cols(row)`, `field_kind(row,
    col)`, `field_uv` / `field_xz`) into dn_pasture, dn_plough, dn_crop, dn_stubble (FIELD_WEIGHTS; rows painted
    along v and turned by `rot`); the rest is rough dn_turf. New 512 px painters in southshore_tex.gd: gravel, dirt,
    worn, pasture, plough, crop, stubble, bunker, solar, rusty, pumpbrick. downs.gd's `rng` still draws round 1's
    numbers (the old 64 px gravel is drawn and dropped); round 2's materials use `_own_rng`.
    downs_props.gd round 2: field boundaries along every lattice line inside the farmland (`_field_edges`, EDGE_SEG 4 m
    pieces; per 24-piece stretch by hash a hedge (a leaf bank with a clump crown, solid; now and then a hedgerow
    tree), a flint wall, a post-and-rail fence or open; gaps by hash), copses (COPSES), wind-bent thorns and scrub on the
    rough ground (`_scatter`, SCATTER 13 m, leaning WIND), round bales on stubble (`_bales`), and SITES (levelled yards
    stamped by downs.gd where clear of the road): a Dutch barn with hay and a trailer, a ruined flint byre, the pump
    house at the combe's head (brick, valves, tank, compound fence, cold lamp), the relay mast (46 m lattice, dishes,
    red beacons at the top and half way, cabin), plus the BUNKER pillbox on the cliff top and the SOLAR field (45 tilted
    tables, inverter, fence, lamp). The farm got a gable floodlight and a lit window. Lights that read from the air:
    farm, barn, pump house, mast beacons, solar lamp. Cost (LOWLIGHT_DOWNS_STATS): ground ~29,400 triangles (round 1
    ~24,800), props far 3,100 / mid ~36,000 / near ~18,000 (round 1: 2,654 / 11,092 / 8,754); build ~5 s warm.
    THE HALFWAY HOUSE's serving hatch: a steel counter under a lit kitchen window and an invented menu board
    (`menu_tex`, "dn_menu"), two stools; `counter` is a usable food counter (tip "food", `Game.buy_food`, prompt via
    `Game.prompt_key("interact")`) appended to stalls.gd `counters`, so it gets steam and a cigarette machine.
    STREET PEOPLE: `scripts/south_crowd.gd` (`world.south_crowd`, after kiln_crowd; finds Southshore and the Downs by
    script in `outlands.districts`) extends city_crowd.gd: 48 m squares stream round the camera like the city's blocks;
    spots are records the builders leave (`people` in southshore_props.gd and downs_props.gd: seat (boardwalk benches,
    the Halfway House bench, the lookout's benches), brazier (poor edge), front (every shopfront bay: lit ones looked
    into, dark ones loitered at), stand (hotel canopies, fish market tables, pier heads, quay heaps, the roadhouse's
    pumps and sign, the lookout), rail (the lookout wall), eat (by the hatch)); walkers walk chains (`_plan_chains`:
    the boardwalk, the promenade's town pavement, the middle street's and back road's north pavements crossing each
    cross street at its mouth, the harbour road) and turn back at a chain's end (`next_node`).
    southshore_props.gd round 2: boardwalk benches facing the sea every 31 m (`_benches`), harbour quay dressing between
    the harbour road and the quay edge (`_quay`: crate stacks on pallets, drums, net heaps, mending racks, a skiff on
    blocks), `people` records, `_gy`.
    Pictures: /home/claude/out/downs2 (before_*, after*_*). Picture script: /tmp/d2/shots.sh (SET="name|eye|at|fov;...").
  - streets.gd (`_south`, run last so no older line's name moves): Southshore's streets in a "south" flavour (SEAFRONT
    LOOP kept) and the Downs road as DOWNS ROAD (at its own height where it climbs).
  - sea.gd: MAP_SIZE 2304 (was 2048) so the shore map reaches the Downs' coast; downs.gd and downs_props.gd in STAMP_FILES.
  Tests outside the repo (/home/claude/exptests): check.gd (roads only, headless `-s`: grade, crest launch at 60 m/s,
  tightest radius, headroom to every other deck, portal feet (ground routes at 0, decks at -0.08); ROUTES="a,b"; CHECK
  OK), drive.gd (headless `--fixed-fps 60 -s`, LOWLIGHT_DRIVE=1, traffic removed; TRIP= a comma list of: part1 (the
  ring's SW corner down the spur, the seafront loop, the back road, up the arterial to the flats south portal), town
  (every cross street and the middle street, 90-degree turns), downs (the Downs road west to east, round the town, and
  back east to west), lookout (up the track, round the pad, down, on along the road), main (spur, loop, west gate, the
  Downs road, the arterial), lookout / lookdown (road to the lookout pad's middle by the track, and back down onto the
  road); fails on leaving the floor, dropping under the road, a wall hit, straying 7 m off the line
  or stopping; LAND=1 then rays every carriageway of Southshore and every lane of the Downs road for anything solid
  or out of level, checks terrain_at / ground_at, five summons and the boats; DRIVE OK), probe.gd (route, terrain and
  ray heights along a lane, S0..S1), shots.gd (several pictures in one run: SHOTS="name|eye|at|fov;...", eye/at
  "x,y,z" or "road:<s>:<across>:<height>" on the Downs road), run.sh (retries a run the memory limit killed).
  The low-memory flags for a headless boot (three agents share 8 GB): LOWLIGHT_NPCS=off LOWLIGHT_VFX=off.
  Pictures: promenade `EYE="150,1.7,771" AT="400,3,768"`; high oblique `EYE="760,80,680" AT="450,0,830"`; arterial over
  the water `EYE="730,40,380" AT="690,8,640"`; the Downs from over the town `EYE="480,160,830" AT="480,10,1060"`;
  the combe viaduct from the cove `EYE="650,24,1150" AT="600,14,1088"`; the west gate looking into the Downs
  `EYE="300,1.7,895" AT="300,6,990"`.
