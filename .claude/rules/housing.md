---
paths:
  - "scripts/housing/**"
  - "tools/dress_dump.gd"
  - "tools/dress_placer.py"
  - "tools/dress_insert.py"
  - "tools/furn_count.gd"
  - "tools/furn_showroom.gd"
  - "tools/home_shots.sh"
  - "shaders/city_view.gdshader"
---
# Housing: bought homes, garages, interiors and furniture

Moved from CLAUDE.md on 16 Dec 2026 (word for word, then corrected that day where it contradicted the code).
Claude Code loads this file when Claude reads or edits a file under `paths` above; the index in CLAUDE.md says
what is where.

- `scripts/housing/` - bought homes, their furniture and decorate mode (merged from a Cursor branch). One node,
  `Housing`, a child of the world, made last in main.gd's `_ready` (`housing.setup(player, hud)`); the computer's
  HOMES module and the phone's HOMES app find it by that name and call `open_board()`. While one of its screens is
  up (`blocking()`), main.gd sends it all input (`input`) and shows its `help_line()`. State is `Game.housing`
  (`owned`, `home`, `layouts`, plus what `_write` adds: shop tokens, stock, moods, finishes) and is saved with the game;
  housing is its only writer. `Game.sleep` asks it for the night's bill (`lodging_due`; -1 means the penthouse rules apply).
  - `homes.gd` - the engine (2,700 lines): buying (`buy`, `ask_price`), choosing which one you wake in (`make_home`), street doors (`_place_door`, `_wall_door`): a listing's door names a zone, an index, a face and an offset (or the Crown deck, or the Heights), and the door is found at run time in a real building wall: in the city, a ground-floor bay from groundfloor.gd's record (`gf.bays`, the ward's in the world meta "gf_ward_bays"), best first those that already show a single door (stairs, closed, glass; ours covers it), never a noodle bar, an awning against it, the named block first and then the zone's nearest; failing that, a wall found by rays (`_cell_wall_spot`); on the deck a tower wall beside a raised street with the player's spot on the walkway (`_deck_wall`); at the Heights a village house on stilts, one door to a house, with steps up to its floor (`_heights_wall`). `_wall_spot` proves the wall (solid, flat, tall, nothing hung in front), keeps the spot between the wall and the kerb, out of carriageways and clear of lamp posts (solid or not: the ward's are read back by groundfloor.gd into "gf_ward_posts"), and snaps the door to the wall's face. `_build_door` builds it in a pivot facing out: the leaf let 0.03 m into the wall, the doors.gd frame standing 0.19 m out (as far as the ground floor's piers), lit bar, canopy under the fascia, solid steps where the floor is over 0.25 m above the ground. No random numbers. The furniture stalls are still found against the old free-standing door spots (`_pavement_spot`), so they have not moved. Check: /home/claude/drtests/doors.gd. `enter` / `leave` (a teleport: the
    interiors stand in a row at `ORIGIN`, far outside the island), decorate mode (`ui` is one of listings, catalogue,
    place, finish, shop, read; the ghost, quarter-metre grid `STEP`, wall snap, stacking on `surface` tops, `fits`
    and the reason shown when a piece does not), comfort (`comfort_score` against `tier_need`, applied to
    `Game.comfort_hunger` and `Game.comfort_pay` on sleeping), light moods (`MOODS`, `MOOD_FOR`; `_apply_mood` sets
    a dark near-grey base light for floors and furniture and the mood's colour on walls and lit trim, so marble stays
    marble; `_push_live_lights` makes main lamps near-white (warm: tungsten; party: dim), accents the mood's colour
    (party: pink/cyan swinging), a cool city glow 0.7 m inside every open window, then glowing pieces;
    `LOWLIGHT_MOOD=neon|warm|blackout|party` forces a mood for pictures), blinds and the
    stacked window views, pets, fish, sitting, readable props, the two furniture stalls (`_place_shops`,
    `SHOP_COMMON`), and live lights pushed into a room (`LIGHT_CAP` 12 per interior). `enter` / `leave` start and stop
    the real city view (`view`, window_view.gd). Only the home he is in is drawn (`_show_inside`, 5 Dec 2026): the row at ORIGIN is inside the
    cameras' 7000 m far plane, and all 26 drawn from the city cost up to ~12,000 draw calls (Crown Avenue 13,900 -> 2,000).
    Check: /home/claude/perf/spots.gd (headless: visible draws by owner and distance per spot), vis.gd (VIS TEST: OK). Door kind "tower" (5 Dec, the tower penthouses): `_tower_wall` finds a
    lobby wall in the foot of the tower at `at` (rays in from 40 m on sixteen headings at the level `y`, nearest the
    centre first, the roof over it at least `tall` high), proven by `_wall_spot`. Its pad buttons are turned into
    the keys each screen expects in `_joy`. `_self_test` (the last 400 lines) is the housing test suite.
  - `garages.gd` - (1 Dec 2026, the user: "car garages at the different apartments that I can park in") each home's
    parking place, made by homes.gd once the doors are in (`homes.garages`). Bays: a roller door in the wall of the
    home's own door, a few metres along it (`_wall_ok` proves the wall, the ground, the approach, posts, other doors),
    else another ground-floor bay of the block; the room behind it stands in a row at INSIDE (out over the sea, inside
    the airspace; own lamps, like a home's). Tiers by price: lockup (<1000), garage, level (4000+: three bays). Heights
    homes get a carport, the penthouse its landing pad plus a street garage in Harbour Tower's own wall ("penthouse_street",
    ground vehicles; owned with the lease), the squat nothing. The street side (detail round 3, 1 Dec 2026; it was a box
    2.6 m out over the pavement) is a recess DEPTH (2.6 m) INTO the building: solid side walls, roof, lit floor and its
    own lamp, a dark BACK block at the far end, a steel frame round the mouth standing FRAME_D (0.4 m) out (as deep as
    the ground floor's piers and steps), the shutter SHUT_Z (0.1 m) behind the wall face (solid while shut, `_set_gate`).
    `garage_cut.gd` opens the hole once every garage is placed (`_cut`): every static scenery mesh crossing a recess
    (island batches, the ward's world.box walls (made into plain meshes), groundfloor.gd's dressing in front) has its
    triangles clipped against the recess's planes, and every box collision shape there is replaced by its pieces
    outside the recess (cut 6 cm under the floor so no lip catches a car; a hidden solid floor carries the car);
    `LOWLIGHT_GARAGE_STATS=1` prints "GARAGE CUT" (about 66 meshes, 35 boxes, 300 ms). `_wall_ok` also proves the
    building solid all through the recess and round its side walls, and refuses a spot whose old portal footprint meets a
    gf.avoids box or a bay with an awning, canopy or pictogram (`_gf_clash`). A vehicle of yours driven into an open
    recess is taken inside once its near end is within BACK + 0.6 m of the back (`_try_in`;
    lined up, straight in or backing in; it comes out straight too, `_try_out`); getting out inside keeps it there
    (`Game.garages`: name -> garage id, pose and `slot`, saved; old saves none, records without a slot get the nearest
    on load). One vehicle per slot (`slots`: three in a level, one elsewhere; `_free_slot`, `_held`): a full garage
    refuses at the door and PARK HOME skips it. `street_point(p)` (and homes.gd `street_point`, which adds a home's door)
    is the street outside a garage room or home (STREET_OUT 3.8 m from the wall face): world.gd `summon_vehicle` and the phone's GARAGE list and MAP use it. Side
    door and shutter prompt walk you in and out; unowned shutters stay shut (red lamp) and offer the listing. Workbench:
    patches aircraft hulls for a fee. Phone GARAGE: where each one is (`where_label`), D-pad right / D: PARK HOME
    (`send_home`). Tips `garage`, `garage_park`. No random numbers from shared RNGs; the layout dump only gains its
    meshes. Hooks: LOWLIGHT_GARAGE=<home id> (+ LOWLIGHT_GARAGE_VIEW=out|open|enter|in), LOWLIGHT_GARAGE_STATS=1,
    LOWLIGHT_GARAGE_TEST=park, then =check on the same XDG_DATA_HOME (drives in, saves, reloads, drives out: GARAGE
    TEST: OK), =old (a save without the key), =slots (three in a level, the fourth to Harbour Tower, the fifth refused,
    a sixth driven at the full door stays out), =tower (drive into Harbour Tower's garage, SUMMON from inside), =pad,
    =carport, =bench (workbench patches a hull and charges).
    Only the garage room he (or his vehicle) is in is drawn, and vehicles kept in the other rooms are hidden
    (`_show_rooms`, 5 Dec 2026: the rooms at INSIDE are inside the 7000 m far plane; ~600 draws from the ward).
    homes.gd `_far_ranges` gives every street door and garage portal part a visibility range of FAR_PARTS 300 m.
    Run the =tower test on a fresh XDG_DATA_HOME (after =park/=check/=slots it failed once on their saved state).
  - `listings.gd` - the 26 homes: rooms (axis-aligned boxes; shared edges become doorways), windows, lights,
    built-ins, the door's zone or kind, and `district`, `grade`, `floor`, `view` for the price (no price of its own). Add
    a home here (append: interiors are laid out by index) and give it a `MOOD_FOR`, a fitout.gd STYLE (and plan or a
    `SHARES` entry) and dressing (at least three readable notes: the self-test checks). An optional `vista` names the
    window view (build.gd `vista_of`; else it follows the door and price). The five added on 2 Dec ("feels real") reuse
    an older home's floor plan, fit-out spans and dressing spots: sumproom (Room 3, Ash Row: a Kiln Sump tenement room,
    unit4c's plan), midflat (Flat 14-6: a Kiln Midline flat, onebed's), skyglass (Glasshouse 31: a Kiln Skyline glass
    tower apartment, highrise's with a north window), shedloft (Shed 9 Loft: a Saltflats shed, dock's), workshop (Over
    the Works: quarters over a Saltflats workshop, loft's). Their doors are kinds "kiln_sump", "kiln_mid", "kiln_sky"
    (`at` a Kiln local (u, v)) and "flats" (`at` a world (x, z)); homes.gd `_kiln_sump_wall` (a Sump tenement bay from
    kiln_ground.gd `people["fronts"]`, dark doorways first), `_kiln_deck_wall` (a bay of a Midline building's deck storey
    or a Skyline tower's lobby, from kiln_decks.gd `buildings` and kiln_deck_build.gd `shopfront`'s bay rule) and
    `_flats_wall` (a shed wall found by rays, facing a road) find them, each proven by `_wall_spot`; `_pavement_spot`
    gives them nothing (the furniture stalls do not move). They have NO garage yet: garages.gd numbers its rooms in
    `order` and puts Harbour Tower's street garage after them, so homes.gd leaves `NO_GARAGE` out of its pass.
    The three tower penthouses added on 5 Dec (branch interiors-view; NO_GARAGE too) have their own plans, glass floor
    to ceiling on two or three sides and a terrace or a second glass room: spireapex (Apex 62: the Spire at 200 m,
    district "spire"), tidecrown (Tidecrown 33: the Crown tower over the seawall at (160, 185), 105 m, terrace over the
    harbour), kilncrown (Skyline 54: the tallest Kiln Skyline tower at (156, -530), 172 m, facing the island). Their
    door is kind "tower" (a lobby in the tower's foot) and their view `view_at` / `view_yaw` (window_view.gd). Optional
    view keys on any listing: `view_up` (metres onto the floor height), `view_yaw` (degrees), `view_along` / `view_out`
    (metres along / out of the door's facade). highrise, skyglass and mansion got taller glass on 5 Dec.
  - `pricing.gd` - (2 Dec) what a home costs: price = `DISTRICTS` rate per m2 (Kiln Sump 12, Saltflats 13, Tallow Ward
    20, docks 22, Heights shore 28, mid blocks 30, Kiln Midline 36, downtown 62, Heights cliffs 95, Crown deck 120, Kiln
    Skyline 130, the Spire 170) x floor area (mezzanines 0.6, balconies 0.35) x the listing's `grade` x (1 + 0.02 per `floor`, at most
    2) x 1.3 with a `view`, to 10 cr; the nightly fee = sqrt(price) x the district's factor. `apply` writes `price`,
    `service`, `district_label`, `level_label` (the board shows both). Ownership is by id: a price change neither refunds
    nor charges. The 18 older homes were tuned to keep their garage tier (garages.gd `_tier`) and comfort need
    (`tier_need`); the highrise pins its old `vista`.
  - `build.gd` - builds a home's shell and each prop from its recipe. A home's materials are its own (own light
    list), so interiors do not spend the ward's 96 lights. Usable things are on collision layer 2: the player's
    ray finds them and the body walks through. Lighting (5 Dec 2026): interior lamps reach `LIGHT_RADIUS` 6.5 m (the
    city's 16-20), so they leave pools with darker floor between; `ambient_for(home, key)` is every material's base
    light: home["amb"] (written by the mood) "room" (near grey: floors, furniture) or "wall" (bare walls, ceiling,
    skirting: they carry the mood's colour); `_lights` marks the main lamps (`light_key`: the first, and any of
    strength 0.5+). `make_home` ends with `Shade.build` and the wear hook (wear.gd); `make_prop` stores the piece's shadow as meta "shade".
  - `shade.gd` - (5 Dec 2026, the user: props "pasted on") contact shadows and darkened corners, drawn with a
    multiply blend (they only darken what is under them; no light nodes, no RNG). `build`: one mesh of gradient
    strips round every wall run in home["walls"] (floor and wall where they meet, wall and ceiling, up the wall where
    another wall meets it; windows cut out; overlaps multiply so corners are darkest) and one MultiMesh of
    rounded-rect shadows (an SDF in its shader, size in INSTANCE_CUSTOM) for the bed, the fridge and the fit-out's
    floor pieces (home["blocked"] with `fit`, a footprint inside another dropped). `footprint(item)`: a piece's
    shadow (none for wall pieces and flat ones); `sync(home)` (homes.gd, every frame inside) adds the visible props
    and show dressing, so placed, moved, hidden (held) and wandering pieces follow and decorate mode's ghost has none.
    Cost: 2 mesh instances / draw calls per home, about 60-80 strip triangles. `LOWLIGHT_SHADE_STATS=1` prints
    "SHADE <id>: ..." per home.
  - `wear.gd` - (5 Dec 2026) wear on every home's shell, owned or not, by class (`LEVEL`; new homes: deco style 0, else
    1): 2 slum (unit4c, capsule, squat, hostel, sumproom, den, vat: grime runs from sills and ceiling corners, damp
    patches, patched plaster, kick marks along the walls, worn floor at doorways and on the way in, ceiling stains,
    taped flyers, surface conduit from the sockets and the switch to the ceiling with a junction box, an extension
    lead and power strip), 1 lived-in (the same, lighter and fewer), 0 elite (no dirt: linear air slots, access
    panels, floor registers, a second socket and data port, a thermostat over the switch). Every class gets the
    contact shadows (wall foot, ceiling line, inside corners, floor along the walls). Placed by rules from
    `home["walls"]` (solid runs, window holes cut out: nothing is laid over a doorway or window), the rooms and the
    spawn, with an RNG seeded from the home id; socket and switch spots repeat fitout.gd's rule. Decals are multiply
    quads (own shader in `MUL_CODE`: blend_mul, no depth write, one shared material; the atlas is interior_tex.gd
    `wear_atlas`), so finishes (`_paint_slot`) and the lighting show through; one mesh for a home's decals, one for its
    flyers (ps1 shader with the home's lights), one per material for the props (Shapes). Nothing solid, no lights.
    Cost per home: +4 to +6 mesh instances, about 300 to 2,000 triangles (`home["wear_tris"]`).
  - `interior_tex.gd` - the interiors' textures at 512 px (plaster, formwork concrete, brushed metal sheets, floorboards,
    furniture timber, ceramic tile, veined stone, rust, cloth, leaves, glass, cupboard fronts) and the window views'
    (tower faces, one painted far skyline per vista, the water streak). `get_tex(name, kind, colour)`; kept in
    user://texcache/interior/ until the script changes (cold start paints them, about 20 s more once; warm starts read
    them). `METRES` is how much wall or floor one tile covers. `wear_atlas` (kind "wear": multiply cells run, drip,
    blotch, scuff, patch, ao in `WEAR_CELLS`; rgb = colour, alpha = amount) and `wear_flyers` (four taped flyers,
    invented text, opaque) are wear.gd's. build.gd `_ensure_tex` lists which key gets which.
    The shell is mapped in the world (ps1.gdshader `world_uv`, tiles per metre from `uv_origin` = the home's origin):
    material keys "wall", "floor", "ceil" and "shell:<key>" (what homes.gd `_paint_slot` lays for a finish), so a
    pattern keeps its size on any wall and the tile's bottom edge sits on the floor. Timber laid on the shell is
    boards (`_laid_key`: wood -> wood_floor); on furniture it is one piece. Walls get a skirting board ("skirt").
    Windows: a deep metal frame, sill and mullions ("frame"); outside, `_city_view` builds two rows of real boxes with
    tower faces 9 to 23 m off (per vista in its `plan` table, own RNG per window) in front of the painted skyline 34 m
    off: since 5 Dec only the fallback for a home with no door (window_view.gd hides it while the real view runs);
    rain is thin streaks in columns that homes.gd slides 0.7 m; blinds are full slats (they cover the real view too).
    Each `home["windows"]` entry carries `anchor`, `axis`, `ww`, `hh`, `out` (window_view.gd reads them).
  - `window_view.gd` - (5 Dec 2026, the user's favourite room is the penthouse because its glass looks onto the real
    city) the real city through every home's glass. `frame_of` carries the home rigidly onto its real place: the biggest
    window's wall onto the facade of its street door (`door_spot`), raised `floor` x 3.2 m (+ `view_up`, kept 3.5 m
    under the roof found by a ray behind the facade), the rest of the home inside the building; or a listing's
    `view_at` / `view_yaw`. One SubViewport sharing the world renders `ViewCam` = that map x the player's camera (same
    fov, `process_priority` 1000 so it follows this frame's camera), near plane pushed to just short of the nearest open
    glass or balcony on screen (`_near`; no glass on screen: no render). An inside-out box round the home
    (shaders/city_view.gdshader: screen-space, unshaded, fog off, rain streaks) shows it through every window and over
    every balcony. 0.5 of the 3D view's pixels (0.4 and every second frame on the Deck); off outside homes; inside, the
    player's camera far plane drops to 160 m (the city 3.6 km off was drawn behind the walls: about 8000 draws to 300)
    and the view camera's is 1500 m. While inside, the SceneTree meta "city_eye" is the view camera: sea.gd's grid,
    boats.gd, city_crowd.gd, vfx.gd's steam and traffic.gd's `_seen` follow it, so the city near the view is the near
    city (lighting.gd still uses the home's own lights). Hooks: LOWLIGHT_CITYVIEW=off (the old backdrop, for before
    pictures), LOWLIGHT_VIEW_AIM=1 (stand back across the room facing the biggest window; =n window n),
    LOWLIGHT_VIEW_STEP=m (that far to the side: parallax pairs), LOWLIGHT_VIEW_STATS=1 (each home's frame and both
    views' draw counts). Test: /home/claude/viewtests/viewtest.gd (headless `-s`, IDS=a,b to pick homes): every home
    renders facing its glass, stops with every blind shut, and leaving stops it and clears the eye: VIEW TEST: OK.
    Not redone yet: the screens, graffiti, posters (furniture shapes and the penthouse: see shapes.gd and fitout.gd).
  - `shapes.gd` - (1 Dec 2026, the `interiors` branch; the user: interiors were "a box with a ramp inside") one builder
    that collects triangles per material key and hands back one mesh per key: `cbox` (chamfered box, 44 triangles;
    `soft` tilts the normals out for cushions), `cyl` (tapered, capped), `clump` (lumpy leaf mass), `blades` (a spray of
    leaves), `cards` (leaves on a panel), `frame` / `frame_flat`; `xf` places everything in a frame (a wall's, a tilted
    stair's). UVs: each face gets the whole texture (the old BoxMesh mapping with `uv_scale` (3, 2)), or with
    `uv_metres` they tile in metres. `item_meshes(item)` turns a catalogue piece's boxes into shapes by rules (`_part`:
    leaves become blades or clumps, a pot under leaves a tapered pot, thin posts round legs, thin rods tubes, small
    square things on surfaces cups and bottles, glowing lumps in lights shades, screens sunk in a bezel, fabric pillowed,
    the rest chamfered) plus per-piece extras (`_extras`: books on bookcases and shelves, back cushions on sofas,
    pulls on storage and kitchen pieces), cached per id. Every piece keeps its size, footprint, id and price, so saved
    layouts load unchanged. build.gd `make_prop` uses it (one MeshInstance3D per material); the listing's bed and fridge
    (`bed_geometry`, `_fridge_shape`), the door's consoles (`_wall_unit`, on the wall since 18 Dec: see the end of this file) and mood lamp (`_stand`, the
    use boxes kept and hidden),
    platform railings (`_rail_side`: posts, rails, glass in deco; the collision box as before) and ramps (`_ramp`: the
    slope stays the walking surface, drawn as a stair of treads, risers, stringers and handrails) are drawn with it.
    The wall-top lit line round every room is now a plain moulding. (5 Dec, `interiors-furniture`) Also `rbox` (rounded
    box: `div` 1 = 48 triangles with a centre point per face that `puff` bulges (pillows, cushions), 2 = 108 with flat
    faces and two-step arcs, 3 = 192), `sheet` (a smooth grid surface facing away from a point: a draped duvet, a
    kotatsu quilt, a canopy), `lathe` (revolved profile: lamps, stools, round tables), `tube` and `within` (draw inside
    an extra transform). `cbox` with a bevel under 4.5 mm is a plain 12-triangle box. `item_meshes` asks
    `furniture.gd` first.
  - `furniture.gd` - (5 Dec, `interiors-furniture`; the user's grade C-: "stacked slabs") hand-built models for about
    55 catalogue pieces (beds, sofas, armchairs, chaise, sectional, chairs, stools, tables, desks, wardrobe, fridges,
    base units, stove, screens, lamps), each inside its piece's w x d x h, about 500 triangles at most (max listed by
    `tools/furn_showroom.gd STATS=1`); unlisted ids still go through shapes.gd's rules. `bed(s, w, d, opts)` (rounded
    mattress, a duvet grid draped over sides and foot with its top turned down, pillows leaning on the headboard;
    headboards panel / tall / slab / deco / rails, legs / plinth / deco, canopy) is also the listing's bed (build.gd
    `bed_geometry`, the penthouse's too); `fridge` the listing's fridge (`_fridge_shape`). Catalogue meshes are shared
    by every home, so style shows through alias keys that fitout.gd `style_mats` binds per home: fx_metal (brass in
    deco, steel elsewhere, rust in the squat), fx_wood (lacquer / timber / steel in works), fx_trim, fx_shell
    (lacquer / enamel). No random numbers (hashes). Pictures: `tools/furn_showroom.gd` (no city, a few seconds: one
    tile per piece and style, IDS, STYLES, STATS=1); costs per home: `tools/furn_count.gd` (loads the city).
  - `propmodels.gd` - (18 Dec, `polish/interiors`) the small things and clutter, reached from furniture.gd's default
    branch: about 34 models for the props most placed by dressing.gd (laundry, towels, books, umbrella stand, coat rack,
    bucket, cable coil, beer, takeaway, noodles, pizza box, teapot, mugs, notes, pocket terminal, plants in pots,
    corner tree, bonsai, candles, trophy, statue, toolbox, go bag, crates, shrine) and six bigger pieces (fern pot, shoe
    rack, aquarium, lockers, battery rack, workbench). Same rules as furniture.gd: inside w x d x h, base centre at the
    origin, front +z, about 500 triangles (the coat rack, corner tree and lockers run to about 650). Anything thinner than
    3 mm vanishes (`cbox` skips boxes under 2 mm). The aquarium has no front face: a lit `water` back, ends and surface
    behind the steel edges, so the weed, rock and build.gd's "fish" animation show.
    Second batch (18 Dec): 25 tabletop things (remote, lighter, chopsticks, magazine, beer bottle, sock, cigarettes, pill
    bottle, herb pot, spray can, tumbler, cigar box, tall mug, tea glass, notebook, cable tangle, holo frame, coin dish,
    tea light, open and upright books, photo frame, rice bowl, records, ashtray), 44 to 354 triangles.
    Third batch (18 Dec): 29 more (cell battery to fish food, plus radio, speaker stack and the arcade cabinet, whose
    side panels are one `poly` fanned from the top back corner). What is left on the catalogue's box rules is mostly
    posters (flat by nature), bookcase, filing, shelf_open, bar_back, hydro_rack and holo_frame_wide.
  - `fitout.gd` - each home's built-in fit-out, replacing the listings' `dress` boxes (no longer drawn; the vat house's
    troughs and grow panels are read from them). `STYLE`: "neo" (ordinary homes, neo-Tokyo: laminate, steel, white
    tile, enamel shades and paper lanterns, a genkan at the door), "deco" (corp, duplex, highrise, skyhold, villa,
    mansion: lacquer, marble, brass and bronze, stepped cornices and hoods, fluted pilasters, panelling with a brass
    dado, coffers in big rooms, sunbursts, drapes under pelmets), "works" (loft, dock: steel beams, cage lamps), "boat",
    "grow", "ruin". `plans()` lists each home's pieces (kitchen, shelves, ac, pipes, tray, beams, ribs, laundry, hooks,
    portal, column, wet, basin, lockers, rack, hearth, sunburst, pool_rim, planters, grow, rubble, deck; spans in the
    listing's `along` convention), then every home gets `_platforms` (joists, edge beams, posts under open corners),
    `_fittings` (a pendant or sconce at every listed light; no new lights), `_windows` (casings, curtains / blinds /
    drapes), `_details` (genkan or inlaid mat, switch plate, intercom, sockets, vent, smoke alarm) and, in deco homes,
    `_deco_room`. `style_mats` binds the furniture alias keys first (see furniture.gd). Kitchen doors are raised-and-fielded
    in deco and have a finger-pull shadow line elsewhere, worktops a 12 mm bevel and a nosing. Whatever takes floor or wall room goes into `home["blocked"]` (entries carry `fit`), counters, units,
    columns and racks are solid. One Shapes builder per home (one mesh per material). No random numbers (hashes).
    A new piece: a branch in `build`'s match and a function; check `LOWLIGHT_HOUSING_TEST=1` (dressing that no longer
    fits shows as `dress <home> miss=...`). The penthouse (home.gd `_dress`) uses the same kit: its old boxes keep their
    collision and use but are hidden (`ghost`), and the shaped bed, wardrobe, desk, chair, uplink kiosk, sofa, table,
    kitchen (fitout's `_kitchen`), bar and stools, fridge, cornice, pilasters, coffers, drapes and balcony furniture are
    drawn in their place; no new ward lights, no RNG.
    Pictures: /home/claude/inttools/multi.sh <worktree> <prefix> <ids> (two views per home, one Godot run),
    /home/claude/inttools/pent.sh <worktree> <prefix> (the penthouse).
  - `catalogue.gd` (+ `smallprops.gd`, `moreprops.gd`, `extras.gd`) - the furniture, about 290 pieces in 13
    categories (`homes.CATS`). A piece is a dictionary: id, name, cat, price, size, `place` (floor, wall, surface)
    and `parts` (boxes with a material key). Add one by appending to the category's function. A new colour is a
    tint (`TINTS`), not a new piece.
  - `dressing.gd` - the hand-placed show dressing and readable notes per home (no scattering: a spot that does
    not fit is skipped). Each list ends with a "# clutter" block (5 Dec: about double the small things: shoes by the
    door, laundry, boxes, cans, plants, books, things on the tables), fixed spots worked out offline by
    tools/dress_placer.py from a tools/dress_dump.gd dump (along the walls, clear of the spawn, the door, the gaps
    between rooms and the way in; snapped onto show tables) and written back by tools/dress_insert.py. A new home's
    entries go before its clutter block; the penthouse block goes at the end of the table. `finishes.gd` - 19 floor, wall and ceiling finishes. `trophies.gd` - 22 free pieces and
    the `Game` stat that unlocks each. `board.gd` - draws the listings board, catalogue and placement bar in the
    computer's palette; it only paints what homes.gd holds.
  Known gaps: its help lines name controls in their own text (they follow `Game.using_pad` but do not go through
  `Game.prompt_key`), and the test suite lives in the game script rather than beside it.

## Fixtures are solid (17 Dec 2026)
The listing's bed and fridge (build.gd `_fixtures`) were only use boxes on layer 2: he walked through them and the
camera sat inside them. `_solid` gives each a layer-1 box like a catalogue prop (92% of its footprint) carrying the use
box's tip, prompt and action. Not where the piece stands on the door block (`door_block`): such a piece stays
walk-through, so keep it off the way in.

18 Dec 2026, layouts fixed (the user: design calls follow the AAA games he cites, so the way in is always clear, as in
Shenmue's house or V's flat): unit4c and sumproom have the fridge ending the kitchen run (fitout kitchen shortened to
-2.13..-0.33); corp's bed has its head to the north wall in the window corner (its bonsai and fern moved to the south-east
corner); the hostel bed is in the far corner; the houseboat's bed is under the south window. No listing's bed or fridge is
on the door block now (villa's fridge stands beside the door, touching the block but not the spawn). A new listing keeps
its fixtures off the door block: a headless check that the fixtures' footprints miss `door_block` catches it.

## The door's consoles are on the wall (18 Dec 2026)
The user: "the standing kiosks are dumb". build.gd `_panels` now mounts the two consoles (decorate, and the home's own
menu; tip `decorate`) flat on the wall at hand height (centre `PANEL_Y` 1.36 m, `PANEL_GAP` 0.4 apart, 0.36 x 0.32,
`_wall_unit`: a dark back plate, an enamel housing or lacquer with a brass bezel in deco, the lit screen, an LED; works
and ruin homes run a cable up to the ceiling), as the door panels in Cyberpunk 2077's flats. `_panel_spots` tries, in
order: the door's wall to the left as he walks in (the switch and intercom are on the right, fitout.gd `_details`),
the right past the intercom (from 1.3 m), the side walls round the corner (when the corner is within 2.4 m of the
door), then one console above the other where only one fits (spireapex, kilncrown: glass corners, the kitchen beside
the door). `_wall_free` needs a solid run of wall (`home["walls"]`: no window or doorway hole) and no `blocked` box in
front between 0.9 and 1.6 m, so `_panels` runs after `Fitout.build`. Each console adds a small `blocked` box over its
face only (a shoe rack under it is fine; a tall piece in front is not), and the mood lamp still stands on the floor on
the other side of the door. `home["entry_wall"]` keeps the door's wall (point, normal, direction, room bounds). A
listing with no free place falls back to the old floor spots with a warning ("has no free wall beside the door"): all
26 interiors find a wall now; a new listing should too.

## Light through the windows, lamp pools (18 Dec 2026)
The survey before: every lamp (radius 6.5) lit a 4 m room evenly, the windows threw no light, the neon ambient was
bright in the pale flats. Now (on LIGHTING HIGH only; LOW is unchanged):
- homes.gd `_push_window_light` puts the four largest windows of the home he is in into the globals gr_wc0-3 (pane
  centre, strength by mood: neon 1.45, warm 0.9, blackout 1.9, party 1.1), gr_wu0-3 (half extents along and up),
  gr_wd0-3 (the light's direction: into the room and down at 0.8, skewed a little per window from a hash of its
  anchor; w = 1 when the blinds are shut) and gr_wk0-3 (the city's colour, cooled and mixed 35% toward white; w = the
  pane count, from width / 1.1 m). `_clear_window_light` zeroes them on the way out. ps1_body.gdshaderinc
  `window_pass` traces each pixel back along the direction to the pane and draws the patch: soft edges that widen with
  distance, the mullions' shadows, the blinds' bands (0.085 m apart, sharper than the patch edge) and a rain dapple.
- Lamps fall off faster: build.gd `FALLOFF` 0.45 sets the materials' `falloff` uniform, which bends the per-pixel
  falloff toward inverse-square (capped at 2x near the lamp), so there is a pool under the pendant and the corners go
  dark. 0 elsewhere (the city keeps the old curve).
- `_apply_mood` "neon" scales the room ambient down to 0.72 in the pale flats (by the neutral's red, 0.18 to 0.4).
Checked (mean luminance of the same view): highrise .276 to .264, family .272 to .287, studio .214 to .216, corp .251
to .238, with p10 down and p90 up (more contrast). Cost on software rendering (llvmpipe, corp): about 3 to 5% a frame.

