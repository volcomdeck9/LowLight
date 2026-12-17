---
paths:
  - "scripts/deck_fronts.gd"
  - "scripts/facade_kit.gd"
  - "scripts/street_kit.gd"
  - "scripts/roof_kit.gd"
  - "scripts/roof_pass.gd"
  - "scripts/deco_kit.gd"
  - "scripts/gantries.gd"
  - "scripts/streets.gd"
  - "scripts/plates.gd"
  - "scripts/sign_paint.gd"
  - "scripts/stalls.gd"
  - "scripts/groundfloor.gd"
  - "scripts/facades.gd"
  - "scripts/facades_hd.gd"
  - "scripts/detail.gd"
  - "scripts/vending.gd"
  - "scripts/textures.gd"
  - "scripts/textures_hd.gd"
  - "scripts/doors.gd"
  - "tools/bake_vending.gd"
---
# The old city's dressing: facades, street and roof kits, signs, stalls, ground floors

Moved from CLAUDE.md on 16 Dec 2026 (word for word, then corrected that day where it contradicted the code).
Claude Code loads this file when Claude reads or edits a file under `paths` above; the index in CLAUDE.md says
what is where.

- `scripts/deck_fronts.gd` - (1 Dec 2026) ground floors on the Crown's deck (y = 12): where a downtown tier or slab wall
  meets a raised street or plaza (points 0.7 m out are `upper.on_deck` and outside every tower part), groundfloor.gd's
  `_face` lays its bays at deck level. Its avoid and obstacle tests are fed the deck-level ones (moved down by DECK) and
  its `bays` record is cut back afterwards, so homes' doors and the crowds still see street-level bays only. Runs right
  after `gf.dress()`. No random numbers. `LOWLIGHT_DECKFRONTS=off` / `LOWLIGHT_DECKFRONTS_STATS=1` (21 runs).
- `scripts/facade_kit.gd` - (1 Dec 2026) real shapes on the street faces of every ordinary block's buildings (the
  boulevards.gd `lots` cells), drawn after groundfloor.gd from its notes: a string course over the shop storey, a
  cornice under the parapet, a downpipe, and by a hash of the building one of "flats" (balconies with solid parapets
  up a run of bays, every storey, an AC unit on some), "zakkyo" (AC units hung on brackets, a stack of lit blade signs
  at one end, added to gf.avoids) or "office" (string courses every two storeys, sparse AC units; docks are always
  office). Storeys and bays snap to the facade textures' 2.5 m world grid, so slabs fall between painted windows.
  Faces that front no street or are blocked (groundfloor.gd `_blocked_ahead`) get nothing; anything that would meet a
  sign already on the wall is skipped. No random numbers. `LOWLIGHT_FACADE=off` / `LOWLIGHT_FACADE_STATS=1`.
- `scripts/street_kit.gd` - (1 Dec 2026) Tokyo street furniture on the ordinary blocks (boulevards.gd `lots`), after
  facade_kit.gd (it borrows its fk_ac / fk_grille keys): concrete utility poles on the side streets (not boulevards; two
  per cell street, moved clear of lamps and gf obstacles; transformer can, ad plate, solid), sagging wires between them
  and service drops to the buildings, vending machines (vending.gd `Vend.stamp`) filling the gaps between buildings along
  a lot's street faces (solid; a cold light by some), an orange traffic mirror on some corners, rows of city bicycles
  (`_bike`, ~150 triangles, step-through frame, basket now and then) in front of a third of the mid shutter bays (one solid
  box a row; never door bays, so homes' doors do not move), and potted shrubs beside lit shop doors (not solid). No random numbers
  (hashes). No pole within a metre of a road deck lower than DECK_CLEAR 11 m (pole 9.4 m and the slab; was 9).
  `LOWLIGHT_STREETKIT=off` / `LOWLIGHT_STREETKIT_STATS=1` (about 356 poles, 286 spans, 175 drops, 342 machines).
- `scripts/roof_kit.gd` - (1 Dec 2026) Tokyo rooftops on the ordinary blocks' mid buildings (boulevards.gd `lots`), after
  deco_kit.gd: a stair hut in the first free corner (door, caged lamp, slab), a steel guard rail round the parapet on most,
  a panel water tank on a stand (on the hut's roof or in another corner) with a ladder, a row of condensers, now and then
  a dish. Keeps clear of island.gd `roof_items` (what `_roof` stood there, recorded after the squeeze; `_discard` drops
  thrown-away blocks' entries) and gf.avoids. No random numbers; nothing solid. `LOWLIGHT_ROOF=off` / `LOWLIGHT_ROOF_STATS=1`.
- `scripts/roof_pass.gd` - (1 Dec 2026, the roof pass; the user: "address the tops of buildings like the 1st floor")
  downtown's stepped towers: every lower tier's setback ring (from `island.towers`) gets a parapet with coping, a
  window-cleaning cradle track (two rails on sleepers), louvred plant at two corners, cooling fans at a third and an
  exhaust stack; sides with an upper.gd pad at that height keep a low kerb and nothing else. After roof_kit.gd; no random
  numbers; nothing solid. `LOWLIGHT_ROOFPASS=off` / `LOWLIGHT_ROOFPASS_STATS=1`.
  Round 2: the plant is `textures_hd.gd` `louvre` (512: galvanised louvre banks, a service door, a warning plate, rust)
  with a self-lit caged lamp over its door; island.gd `_stepped` draws the tier band of every tier that has a tier above
  2.8 m lower (its `_mark` stays, so upper.gd's pads do not move), so it no longer reads as a lit line under the coping;
  `rf_coping` darker (0.37). The rest of the pass is in the builders,
  with no draws added or removed: island.gd `_roof` (coping over the parapet, `rf_coping`; the neon line round one roof
  in seven is gone, its numbers still drawn; the lit skylight slab is a curb and wired glazing, `rf_sky_warm` /
  `rf_sky_cool` = textures_hd.gd `skylight`; a piece that would stand in another on the same roof is skipped; AHU on a
  plinth with a duct, tank on legs with a lid, billboard on a frame), the dock sheds (parapet and coping, framed
  skylights on curbs, ventilators, a plant box; were three lamp slabs), the ziggurat (parapet and coping per terrace,
  was a neon line), the ward (detail.gd `_roof_edge`: parapet and coping, condensers; the black plant cube is a stair
  hut with a door and lamp), Kiln's Midline buildings (kiln_deck_build.gd `_roof`: parapet and coping). Every flat roof
  material "roof" is textures_hd.gd `roof` (512 bitumen membrane: lapped strips, gravel, ponding, patches, a paver
  walkway, drains; no self-lit dots; the old 64 px painter still runs for its draws).
- Screens and shutters at 512 (1 Dec 2026, the detail queue; the old 64 px painters still run for their draws):
  textures.gd `ad_screen` -> textures_hd.gd `ad_screen` (stalls' "stall_ad": a product shape in the ad's colours, a line
  of invented script, small print, a price tag, a dead pixel column, worn lightbox frame), `screen` -> `screen` (home and
  housing terminals, 256 px rows of invented script), `shutter` -> `shutter` (corrugations, lock rail, and when tagged
  sprayed tags in invented letterforms with outline, highlight and drips), then `gritted(..., "metal")` as before.
- `scripts/deco_kit.gd` - (1 Dec 2026; the user: "art-deco futurism for high society") crowns on downtown's towers, read
  back from `island.towers` after everything else: on each stepped tower's top tier a bronze cornice, three pale-stone
  setbacks with pilaster ribs, warm-lit slots between the ribs, stepped corner blocks and a stepped bronze needle with a
  beacon; on each slab a cornice and a stepped parapet. Inside the top's footprint (the cornice is flush where a landing
  pad hangs off that roof, `_lip`); not `_mark`ed, so upper.gd and combat.gd's tower grid do not know it (machines may
  clip a crown). No random numbers. `LOWLIGHT_DECO=off` / `LOWLIGHT_DECO_STATS=1` (15 towers, 14 slabs).

- `scripts/gantries.gd` - (2 Dec, "feels real") sign gantries over the highways (`world.gantries`, built after
  `roads.build()`, `light()` after the light pool is complete): on the ring, the east bridge and arterial, the north spur,
  the north bridge and the kiln link, two before each exit (a route that `diverge`s from it or `merge`s into it; LEAD
  170 m and twice that, else 0.55 / 1.5 times) and approach signs before the routes that end in a district (`ENDS`).
  The traffic it speaks to is the one heading the way the exit leaves; the panel hangs over the half of the deck the
  exit is on. A steel truss on two legs outside the barriers (solid; the truss and panels are not), the panel's
  underside CLEAR 5.8 m over the deck, small lamps over it (island pool). Panels (512 x 256, painted with
  sign_paint.gd, legend self-lit): arrow, exit numeral, the place name (`PLACES`: names the game uses), invented
  script. A spot is skipped where another deck runs alongside (taper), a deck passes low overhead, a cable-stayed tower
  is near or another gantry is within MIN_GAP; nudged between two lamps. Hashes only; traffic.gd untouched.
  `LOWLIGHT_GANTRIES=off`, `LOWLIGHT_GANTRY_STATS=1` (each gantry, each skip and why). 19 gantries.
- `scripts/streets.gd` - (2 Dec) street names (`world.streets`, made after the districts): every line (the city's
  lattice per `x`/`z` index, the Crown's raised streets under the same names, avenues.gd's curves, the Saltflats' and
  Kiln's ground `roads`, Kiln's deck streets per level from kiln_decks.gd `lanes`, the highways from roads.gd routes)
  gets an invented name from a hash of its key and SEED: syllables in a house style per `FLAVOURS` (city, kiln, flats)
  plus a suffix by kind (ST, AVE, LANE, ROW, WAY, BOULEVARD, CUT, STAIR, ROAD, DRIVE, WALK, PARADE, RING, BRIDGE,
  LINK, ...); `KEEP` holds names the game already uses (KILN LOOP, PERIMETER LOOP, FLATS STRAIGHT). Segments in a
  16 m grid; `line_at(p)` / `street_at(p)` (at p's level: street level under 6 m, a deck or highway within 3.5 m of
  it), `number_at(p)` (every 5 m along the line, odd one side, even the other), `address_of(p)`, `map_lines()` (rank 0:
  main streets). No RNG. `LOWLIGHT_STREETS_LIST=1` prints every name (99 lines).
- `scripts/plates.gd` - (2 Dec) street name plates and door numbers (`world.plates`; waits for physics and for the
  homes' doors): a pole with two plates (each along its own street; enamel lightbox, name in capitals over invented
  script, colours per district in `LOOKS`) in one corner of every crossing of two named lines at the same level, the
  corner by hash, proven floored and clear by the physics world; a number plate beside each groundfloor.gd door bay
  (`gf.bays`, "gf_ward_bays"; not the bays a home's door took). Own batches per 128 m and atlas (512 px atlases of
  names and numbers), lit from the island pool; nothing solid, no RNG. `LOWLIGHT_PLATES=off`, `LOWLIGHT_PLATES_STATS=1`
  (about 315 poles, 729 numbers). `poles` ([foot, line a, line b]) and `done` are read by the street people. homes.gd `_door_number` puts the number on each home's door (`_build_door`).
  `scripts/sign_paint.gd` is the painting both use: a 5 x 7 capital font, digits, arrows, invented script, wear.
  The HUD (main.gd `_street_tick`, `street_label`): the street he is on near the bottom, on foot or driving at street
  level (a highway's name on a highway; nothing in the air or indoors): a new name holds STREET_SETTLE 0.6 s, fades in,
  stays STREET_HOLD 4 s, fades out. The phone's MAP (`_street_names`): names along the main streets (rank 0; the rest
  above STREET_ZOOM px a metre), on the longest straight on the map, never upside down, at most STREET_MAX, none crowding
  another; under the chosen place its address (magenta once it is the waypoint).

- `scripts/stalls.gd` - street life outside the ward: a kit of small structures (bodega, noodle
  bar, market stall, kiosk, vending row, booth or info pillar, food cart, crate heap, sign tower,
  sign gate, nobori banner, lantern string), built in a local frame (`_face`, `_b`) into the
  island's batches. `plan()` picks the night-market blocks (`markets`, `flavour`, `layout`,
  `lanes`); `market(cell)` fills one with lanes from `LAYOUTS` lined with pieces chosen by the
  weights in `PIECES` (add a piece there and in `_piece`); one noodle bar per market is a
  usable food counter (`counters`). A market on the waterfront (road audit round 4, boulevards.gd `clip_lines`) is
  built twice from the same numbers: the old way into scratch (so the RNG after it is as before), then with every
  piece, gate, lantern string or nook that reaches past the waterfront's building line run into scratch (`_drop`,
  `_clipped`), the usable noodle bar and sign tower kept to rows whose first piece stays (`_head_clipped`).
  `dress()` puts props on the pavement of some ordinary
  blocks (`dressed`). Own RNG; materials are keyed `stall_...`. `_lathe` (turned shapes, single-sided, capped) draws the
  paper lanterns (`_lantern`: six-sided barrels on strings, carts and gates; were cubes) and the bins (no new draws).
- `scripts/groundfloor.gd` - ground floors: the street-facing bottom storey of every building (island.gd's mid towers and
  slabs, core tiers and slabs, dock sheds, the Spire, the ziggurat, Harbour Tower; avenues.gd's stepped strips; the ward's
  towers) dressed as bays of shopfront, noodle bar, boutique, lobby, clinic, capsule hotel, shutter, half-up shutter,
  loading door, closed shop or stair door (`VARIANTS`, weights per district in `ZONES`), with piers, a fascia and sign
  band, and an awning, canopy or pictogram box. island.gd calls `note(pos, size, zone, kind)` as it puts a building up and
  `avoid(pos, size)` for each sign it hangs (upper.gd too); `dress()` runs before the island commits and draws into its
  chunks under keys "gf_fronts" / "gf_kit" (two 512 atlases painted here, cached in user://texcache/gf/). `_discard`
  holds and releases the notes so thrown-away blocks are not dressed. The ward: detail.gd records its shop or door span
  per face (`gf_x` / `gf_z` on the tower) and its wall props (`gf_props`), then `ward(detail)` fills the rest into
  detail.gd's batches. Every choice is a hash of the building's position, side and bay (`_h`): no random numbers, so
  nothing else moves. Nothing is solid; a bay goes flat where a prop, lamp post or column stands close (`_room`).
  Faces at least `STREET_FACE` from the block centre front a street (avenues strips: if open ground is ahead).
  Door bays (glass, lobby, dock, dark, stair) get `_casing` (detail round 2): two-layer steel jambs, a head and a drip cap,
  cut back to the bay's `room`. Lights: one island `_light` per `LIGHT_EVERY` faces with a lit bay; none in the ward. `LOWLIGHT_GF=off` leaves them
  out (before/after pictures), `LOWLIGHT_GF_STATS=1` prints counts and timings. The Crown deck's level (y = 12): deck_fronts.gd.
- `scripts/facades.gd` - the 23 building face textures, each tagged with the districts it
  suits. The ward uses the `mid` ones. Add new faces here and list them in `all()`. These are the old 64 px
  painters; every one now hands over at its end to a 512 px repaint (brick, tenement, neon_frames in
  textures_hd.gd; all the others in facades_hd.gd).
- `scripts/facades_hd.gd` - the 512 px repaints of curtain, fins, corporate, braced, screens, deco, megablock, hotel,
  brutalist, patchwork, industrial, datacentre and warehouse, on textures_hd.gd's kit (`Hd._slab`, `Hd._window`, ...)
  plus its own (`_office` lit interiors, `_glass` dark glass with a running sheen, `_lit_set`, `_glyphs`, `_digit`).
  Same rules as textures_hd.gd. Called through its own `FHd.cached` (files `fhd_*` in user://texcache/fhd/, keyed on
  this script and textures_hd.gd, pruned by stamp; a memory cache, since `all()` runs twice). Cold start paints
  them (about 5 s of the ~14 s cold load); warm starts read them.
- `scripts/detail.gd` - the detail pass, run after the district is built: kerbs, road
  markings, street lamps, shopfronts and awnings, facade units and pipes, blade signs,
  rooftops, street furniture, lanterns, footbridges, alley junk. Uses
  its own RNG (so it never changes the layout) and merges static boxes into one mesh per
  material (`_box`). Add new set dressing here.

- `scripts/vending.gd` - the vending machines: the user's three models (`models/vending/vm<n>.res`; 1 drinks 1.09 m wide,
  2 drinks with a lit top sign 1.14 m, 3 hot food 0.74 m; all about 1.9 m tall, 142-202 triangles) in nine repainted skins (`vm<n>_<skin>.res`, island material keys of the same name, defined by
  stalls.gd). They stand wherever a box machine used to: the bodega recess (`stalls._machine`), vending rows (`_vending`
  packs models into the span), pavement "machine" items, the Crown walkways (upper.gd) and the ward (`Vend.node`, a body
  of its own, detail.gd). `choose(spot, slot width)` picks the model and skin from a hash of the spot (no RNG draws);
  a slot takes models up to `SPILL` wider than it. The old box code's random numbers are still drawn, so nothing moves.
- `tools/bake_vending.gd` - bakes those meshes (front to +Z, scaled 0.87, origin at the middle of the footprint) and skins
  from `models/vending/src/` (FBX plus `clean/`, the pack's white textures with every photographed area painted out: the
  supplied textures were photos of real brands and are not in the repo). Body tint per colourway (`SKINS`), then the
  display, posters and stickers painted from code (`AREAS`, `_paint_<n>`): invented drinks and dishes, print with no words,
  display glass self-lit. Skins are 512 px: `AREAS` are in the 256 px layout and `K` scales them.
  `godot --headless --path . -s res://tools/bake_vending.gd`.

- `scripts/textures.gd` - procedural textures (walls, road, paving, wood, plaster, fabric,
  panels, screens, signs, shopfronts, awnings, vending machines (`vending`: now only the cigarette machines and
  random numbers the city shares; the street's machines are vending.gd), vehicle skins). These are the original
  64x64 painters; one that has been repainted hands over to textures_hd.gd in its last lines.
- `scripts/textures_hd.gd` - the 512x512 painters (256 until 29 Nov; layouts are in "u", k = t / 64) (so far: road, paving, the street grate and manhole pieces,
  and the brick, tenement and neon-frame building faces; the other building faces are in facades_hd.gd) and their kit (`_noise`, `_slab`, `_window`, `_crack`,
  `_run`). To repaint a texture: add a painter here with its own RNG (`_rng(name)`), laid out in "u" (one old
  pixel = 4 new ones) so the tile covers the same ground, and return it from the end of the old painter. Leave
  the old painter's body alone: it still runs, because the random numbers it draws are shared with the city.
- `scripts/doors.gd` - the doors: 256x512 leaf textures painted once per kind and trim colour (no RNG draws), brushed
  steel, and `frame()` (jambs, lintel, threshold, lit bar). Used by homes.gd `_place_door`, build.gd `_entry_use`
  (material keys "door", "door_frame"; since detail round 2 `frame` adds a stepped-out architrave and a drip cap over the
  head), home.gd's lift, tube and street door (which still draw and drop their old
  panel textures to keep the shared RNG in step).
