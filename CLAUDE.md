# LOWLIGHT (working title)

Single-player life sim in a neon sci-fi dystopia, rendered in a PS1 style.
Engine: Godot 4.4+ (developed against 4.5), GDScript. Read DESIGN.md for the game design.

## Run
Open the folder in Godot and press F5. Controls: WASD, Shift, Space, E, Esc; C switches
view (third/first person on foot, outside/cockpit in the hover car). Tab pulls up the phone
(on foot): W/S select, E or Enter choose, Esc back, Tab puts it away.
Gamepad (any standard pad, used alongside keyboard and mouse): left stick move/steer, right stick
look (on foot), RT/LT gas/brake (also forward/back), A or RB jump/handbrake/climb, LB or stick click
run/descend, X use, Y view, D-pad up or Back phone, Start free mouse. In menus: D-pad (or left-stick
flick) select, A choose, B back, LB/RB next module, X pay lease, Start deal/draw; on STATUS, Y (I) invert-Y,
Back (O) JET assist, L-stick click (V) sound volume and R-stick click (M) music volume.
Aircraft (HALCYON, PETREL) fly in two modes; R-stick click or F switches between them in the air.
| | pad | keys |
|---|---|---|
| HOVER (as before) | L-stick steer, RT/LT thrust, A or RB up, LB or L3 down | W/S thrust, A/D turn, Space up, Shift down |
| JET | L-stick pitch (pull back = nose up) and roll, RT faster, LT slower and airbrake, LB/RB yaw, A or L3 boost, R-stick look | W/S pitch, A/D roll, Q/E yaw, Shift faster, Ctrl slower/airbrake, Space boost |
| weapons (both modes, airborne) | B gun (hold), X missile, D-pad down flares, D-pad left/right next target | LMB or J gun, RMB or K missile, X flares, R next target |
Y / C switches view in both. In the air X and (in JET) E do not ask to get out (`main._weapon_hands`).

## Layout
- `project.godot` - window is 1280x960; the 3D view renders at 320x240 (see main.gd).
- `scenes/main.tscn` - one Control node. Everything else is built in code.
- `scripts/main.gd` - SubViewport setup, HUD, input routing, debug hooks. `_pad_key` is the one place a pad button becomes the
  key a menu (computer, phone) expects; `Game.using_pad` follows the last device used (`_note_device`).
- `scripts/game.gd` - autoload `Game`: clock, credits, hunger, energy, rent, courier rank and
  fees, the express clock, the lease buy-out (the goal), save file, and the input table
  `BINDINGS` (key and pad inputs per action). `Game.prompt_key(action)` names the control for
  the device in use ("E" or "X"); use it for any text that mentions a key.
- `scripts/world.gd` - generates Tallow Ward (the four by four blocks around the origin), its
  props and lights, and runs the courier work: quotes, the three offers on the computer,
  terminals, drop points, the target marker and beam. `APT` is the penthouse floor.
  `summon_vehicle(car)` puts a parked vehicle in a lane of the land street nearest the player.
- `scripts/home.gd` - the player's penthouse on Harbour Tower (block `Island.HOME`, floor at
  60 m): room, glass wall, balcony, landing pad for HALCYON, furniture, bed, computer, fridge,
  courier uplink, lift (to the tower's street door) and tube (to Tallow Ward). Positions are
  relative to `world.APT`. `world.indoors()` says where it does not rain.
- `scripts/island.gd` - everything outside the ward, on the same 28 m street lattice
  (cells -6..11 on each axis): the land mask and coast, seawall, sea, three district types
  (`core` downtown towers, `mid` housing, `dock` waterfront), the Spire and the ziggurat
  landmarks, Harbour Tower, street lamps, kerb, coast and roof lights, rooftop clutter, air
  traffic (high lanes and street lanes), courier drop points and terminals outside the ward,
  the airspace limit. Scenery is merged per material
  per chunk (3 x 3 blocks) with one collision body per chunk. Add districts, landmarks and
  large scenery here.
  Downtown's towers record their parts as they are built (`island.towers`, `_mark`: tiers, slabs, the
  Spire, and fixtures such as fins and screens); upper.gd fits its decks and pads round them. Keep the
  random numbers `_core_tower` draws unchanged, or the whole city reshuffles (`_discard` builds a plaza
  block's tower into scratch and throws it away for that reason).
- `scripts/roads.gd` - raised and sloped roads from a route table (`all()`): the expressway
  ring offshore at 14 m with its harbour bridge, and four slip roads up from coastal streets.
  A route is control points (Vector3) plus width, lanes, pylon and lamp spacing and options:
  `climb` spreads the height into one eased grade, `merge` runs the end alongside an earlier
  route and tapers it away (barriers between decks at the same level are left out
  automatically), `towers` adds cable-stayed towers. Add a road by adding an entry.
  `plan()` (before the island, which opens its seawall where a road climbs over it) does the
  geometry; `build()` makes one mesh per material and one trimesh body per 24 sections.
  `bank` (degrees) tilts a route into its bends (smoothed, forced flat near towers and merges;
  `tilt` per section is the drop toward the right edge; `_at` shears points by it).
  Queries: `deck_height` (follows the tilt), `on_deck`, `blocks_street` (used by `summon_vehicle`),
  `lane_pose(route, s, across, forward)` (where a vehicle sits), `nearest_section`.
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
- `scripts/traffic.gd` - scenery traffic on one route (the ring): ~38 vehicles per km as
  MultiMesh instances (car and lorry, body plus lamp meshes), right-hand lanes, per-lane speed
  bands, queueing behind the vehicle ahead and braking for the player's vehicle. Eight invisible
  StaticBody3D boxes follow the vehicles nearest the player so the car has something to hit.
  One held up beside the player's car for WEDGE_TIME drives on through it without its box (`_unwedge`).
  Add traffic to another route (it needs `lanes`) with `Traffic.new()` + `setup(world, "name")`
  in world.gd; tune counts, speeds and colours in the const block at the top.
- `scripts/stalls.gd` - street life outside the ward: a kit of small structures (bodega, noodle
  bar, market stall, kiosk, vending row, booth or info pillar, food cart, crate heap, sign tower,
  sign gate, nobori banner, lantern string), built in a local frame (`_face`, `_b`) into the
  island's batches. `plan()` picks the night-market blocks (`markets`, `flavour`, `layout`,
  `lanes`); `market(cell)` fills one with lanes from `LAYOUTS` lined with pieces chosen by the
  weights in `PIECES` (add a piece there and in `_piece`); one noodle bar per market is a
  usable food counter (`counters`). `dress()` puts props on the pavement of some ordinary
  blocks (`dressed`). Own RNG; materials are keyed `stall_...`.
- `scripts/facades.gd` - the 23 building face textures, each tagged with the districts it
  suits. The ward uses the `mid` ones. Add new faces here and list them in `all()`.
- `scripts/detail.gd` - the detail pass, run after the district is built: kerbs, road
  markings, street lamps, shopfronts and awnings, facade units and pipes, blade signs,
  rooftops, street furniture, lanterns, footbridges, alley junk. Uses
  its own RNG (so it never changes the layout) and merges static boxes into one mesh per
  material (`_box`). Add new set dressing here.
- `scripts/player.gd` - player controller with a third-person camera (default) and a
  first-person one, interaction raycast, getting in and out of vehicles.
- `scripts/hero.gd` - the player's stand-in body (`models/hero.scn`): idle, walk, run and
  jump clips, turned to face the way he moves. Drawn like the street characters.
- `scripts/car.gd` - builds and drives one vehicle from a recipe: body and canopy skinned
  from cross-section tables, shared neon trim, chase camera. Ground cars keep momentum
  (`vel`) separate from heading; sideways grip drops when the tyres let go (handbrake or a
  hard throw), which is the drift. Slopes (`_grade_pull`, `_traction`, `_speed_cap`, `_holds`, `_roll`,
  `_side_slip`): gravity pulls along the floor, the tyres drive up to the recipe's `hill` grade, uphill top
  speed falls, downhill it may run OVERSPEED over, open ground (`off_road`, `_on_open_ground`) slows it by
  `rough`. Jumps: `_keep_or_launch` snaps over small crests and flies (`_air`, ballistic) where the ground
  falls away faster than LAUNCH_SPEED (ROAD_LAUNCH on roads); `_land` dips the body. Hover flight is in `_fly`. Its textures
  (`car_skin`, `car_glass`, `car_tail`, `car_wheel` in textures.gd) match the mesh's UVs.
- `scripts/skid.gd` - shared tyre marks and smoke (two MultiMeshes) for sliding cars.
- `scripts/flight.gd` - JET mode for the aircraft (`car.jet`): car.gd's `_fly` calls `step` first, which returns
  false in HOVER (the hover code runs untouched) and flies JET and the disabled fall (DOWN). Full attitude in `att`
  (nose +Z, +X the left wing); the root keeps only the heading, the shell the rest (so the cockpit camera rolls).
  Speed along the nose set by the triggers (`min`/`cruise`/`max`, `boost` on a tank), rates from the stick,
  auto-coordination (`COORD`), assist roll-to-level (`Game.flight_assist`), energy (`GRAVITY_SHARE`,
  `TURN_BLEED`), stall below `min` * STALL_SHARE, crash over CRASH_SPEED (signal `crashed`, back to HOVER),
  chase camera with partial roll and free look. Tuning: DEFAULTS, overridden per aircraft by the recipe's "jet".
- `scripts/weapons.gd` - every weapon and projectile: the `WEAPONS` table (kinds gun, missile, decoy), mounts
  (`make_mount(owner, muzzle, loadout, team)`: any node can carry one; `fire`, `refill`, `incoming`), tracer
  rounds (one ray at firing says where they stop on the world), homing missiles with smoke trails, flares that
  steal missiles, sparks, explosions and falling wreckage. Pools: one MultiMesh each (rounds through
  `shaders/vfx_streak.gdshader`, lights through vfx_glow, smoke through vfx_puff, missiles and wreckage
  through `world.mat`), written as whole buffers once a tick. Hits come from combat.gd's `targets` list only.
- `scripts/combat.gd` - `world.combat`: the player's airframe per aircraft (hull, shield, mount; recipe `armour`,
  `weapons`, `muzzle`), target pick and cycle, missile lock, lead point and pad aim assist, damage, the disabled
  fall and tow (fee), rearm/repair on the home pad and upper.gd's pads, `ENCOUNTERS` (contracts: title, brief,
  where, groups of [kind, count], pay, unlock), the JOBS offer, spawning near the marker, win/flee/fail,
  `instant` (the test hook), the tower grid machines steer by (`tower_at`), HUD queries (`warnings`, `lead_point`).
- `scripts/bogey.gd` - one hostile machine: `BOGEYS` (stats, guns, difficulty numbers) and `PARTS` (its
  low-poly mesh, built once per kind by `make_mesh`), JET-like kinematics, the state machine (patrol, pursue,
  evade, extend, regroup) and `_avoid_all` (ground and sea with `min_alt`, towers, a ray along the nose, the
  ceiling, the airspace edge).
- `scripts/flight_hud.gd` - the flight display for the outside view (heading tape, speed and
  altitude boxes, status line), and the host for the cockpit layer.
- `scripts/cockpit.gd` - the cockpit view as pixel art at 320 x 240, in its own low-resolution
  viewport: geodesic canopy frame and dashboard painted once into a texture, then the moving parts each
  frame (green head-up display, radar CRT, status CRT, attitude ball, four gauges, warning
  lamps). Text uses its own 3 x 5 pixel font. Keep it chunky: whole pixels only, no smooth
  lines or scalable fonts.
- `scripts/vehicles.gd` - the fleet: thirteen recipes, eleven ground vehicles and two aircraft (shape tables, colours, wheels, handling,
  extra parts, parking spot, `hill` climbable grade and `rough` off-road ability; aircraft also `jet`, `armour`, `weapons`, `muzzle`). Add or change vehicles here, not in car.gd. All vehicles are
  original designs with invented names; do not copy real cars or use real brand names.
- `scripts/computer.gd` - the home computer, a cyberdeck console (STATUS with the lease,
  JOBS with three contracts to pick from, POKER) drawn with `_draw` and driven by keys forwarded from main.gd. Its palette,
  chamfered panels, brackets and meters follow the user's "Exosuit Command Deck" artifact;
  keep new modules in that style. Fonts are in `fonts/` (Chakra Petch, IBM Plex Mono, OFL).
- `scripts/phone.gd` - the phone (Tab, on foot): a handset drawn with `_draw` in the computer's
  palette that slides up from the bottom-right; home screen of app tiles, of which GARAGE works
  (lists `world.cars`, SUMMON calls `world.summon_vehicle`). Pauses the game while up; keys are
  forwarded from main.gd. Add new apps to `APPS` and give each a `_draw_` screen.
  The MAP app draws the island top-down (districts, expressway and ramp feet from `roads.routes`, landmarks,
  drops, vehicles, the player) and sets a waypoint (`phone.waypoint_hint`, shown on the HUD), cleared on
  arrival by `_check_arrival` (15 m on foot, 20 m in a vehicle, level distance).
- `scripts/poker.gd` - five-card draw (Jacks or Better) rules and hand scoring.
- `scripts/npc.gd` - street characters, currently switched off (`NPCS_ENABLED` in world.gd; the
  code, model and animations are all still here). One is always present: the girl in the
  penthouse (`world._spawn_roommate`). When on: `models/character.fbx` (Mixamo rig plus the dance)
  with `models/character_painted.res` as the mesh. Walkers follow the street grid using a
  walk loop from `models/anims/`; a few dancers stand on the spot. Looks (outfit, hair and
  skin tints) are materials made in `world._spawn_npcs`.
- `tools/paint_character.gd` - bakes vertex colours and outfit/hair masks (in UV2) onto the
  character from the two reference views in `tools/ref/`, writes `character_painted.res`.
  Rerun it after changing the FBX or the reference images.
- `tools/bake_hero.gd` - builds `models/hero.scn` from the rigged source GLB (not in the
  repo): projects `tools/ref/hero_front.png` onto the model as vertex colours and keeps
  an idle pose, walk and run loops and a jump (run and jump are converted from separate
  Mixamo FBX files). The rig is Z-up, so root motion is removed in scene space; each
  clip records its natural ground speed, which `hero.move` uses to keep the feet from sliding.
- `tools/bake_figure.gd` - turns a textured, unrigged model into a vertex-coloured mesh
  (subdivides it, samples the texture, drops the UVs), to be stood in the world with
  `world._place_figure`. Nothing uses it at present (the test robot it made was removed); such a
  figure has no skeleton, so it is a fixed pose.
- `tools/extract_stand.gd` - makes `models/anims/stand.res`, her standing pose.
- `tools/extract_walks.gd` - turns Mixamo walk FBX files into small on-the-spot loops in
  `models/anims/`. The source FBX files are not in the repo.
- `scripts/textures.gd` - procedural textures (walls, road, paving, wood, plaster, fabric,
  panels, screens, signs, shopfronts, awnings, vending machines, vehicle skins).
- `shaders/ps1.gdshader` - vertex snap, affine UVs, vertex lighting, smog (thinner with
  height; lit pixels carry further), optional texture scroll.
- `shaders/sky.gdshader` - the sky: haze, city glow, clouds, stars, ringed planet, moon,
  lightning, and a far city on the horizon (thickest to the east, the penthouse's view). Its `haze` is set from `World.FOG` so distant buildings fade into it.
- `shaders/post.gdshader` - rain streaks (off indoors), then 15-bit colour and dithering.
  Screen touches set by vfx.gd: `fringe` (red/blue split toward the corners), `flash` (the sky's
  lightning lights the top of the frame; its clock copies sky.gdshader's), `vignette`, `scanlines`.
- `scripts/vfx.gd` - every visual effect, one node (`world.vfx`, made last in world.gd's `_ready`), reading the
  finished world and never changing how it is built: wet streets (sets `wet` and the Crown's `dry_mask` on
  road/paving/deck-tile materials, found by texture), neon life (one sign material in 8 flickers, one in 12
  drifts in colour, tower beacons blink), steam (one pooled MultiMesh of dithered puffs from noodle counters,
  street vents and rooftop stacks, the nearest 14 vents within 80 m; also car spray and aircraft downwash),
  five holograms (Crown plaza figure, Spire banner, market koi, harbour emblem, ward banner; textures
  `Tex.holo_*`), three searchlights, strobes on the air traffic and tallest towers, thruster glow, and
  the post-pass settings. Tune in its const block; `set_enabled(name, on)` switches one effect;
  `sheltered(p)` says where the deck keeps the rain off. Add an effect: a name in `EFFECTS`, a `_build_`
  function called from `setup`, a branch in `set_enabled`. Add steam vents in `_plan_emitters`.
- `shaders/vfx_*.gdshader` - the effects' shaders, all sharing `vfx_common.gdshaderinc` (ps1's vertex snap and
  smog, a Bayer dither): `vfx_puff` (puffs moved by the shader from their birth time, screen-door dithered),
  `vfx_glow` (camera-facing lights, blinking per instance, never under 1.6 pixels), `vfx_holo` (additive mask
  with scanlines, sweep and glitch tear), `vfx_beam` (additive cone).
- `scripts/audio.gd` - every sound, one node (`world.audio`, made last in world.gd's `_ready`, after vfx; null with
  `LOWLIGHT_AUDIO=off`). Synthesises all sounds on a worker thread at startup (about 2.5 s on two cores; nothing is
  heard until they are made, then the mix fades in over 1.5 s) and keeps the AudioStreamWAVs. The `SOUNDS` table:
  name -> bus, `db`, `vary` (random pitch/level per play), `max` instances, `cool`down, `loop`, `unit` (m at full level
  for a 3D sound; 0 = flat) and `far`. API: `play(name, at, db, pitch)` (pooled one-shots: 14 in 3D, 10 flat),
  `play_later(delay, ...)`, `set_loop(key, name, level, pitch, at)` (a channel per key, made once, eased every frame;
  level 0 fades it out and stops it; a positional channel told to jump more than 12 m fades across), `muffle_world`,
  `duck_world`, `engine_load`. Voice cap `VOICES` (24: one-shots, loops and music together; loops at most 14; at
  the cap the quietest one-shot gives way). Buses made in code: Master <- `world` (low-pass and duck) <- `ambience`,
  `sfx` <- `vehicle` (low-pass that opens with the throttle); Master <- `foley` (the player's own steps and hands,
  never muffled), `ui`, `music`; Master ends in a hard limiter at -1.5 dB. Levels per bus are in
  `Game.audio` (saved; STATUS on the computer steps master and music with V and M). `attach_ui(main)` (main.gd)
  lets it hear the phone, computer and housing board. Test hook: `start_recording()` / `save_recording(path)`.
  To add a sound: a recipe and a SOUNDS entry; a loop: the same with `"loop": true`, then `set_loop` from a reader.
- `scripts/synth.gd`, `synth_machines.gd`, `synth_world.gd` - the synthesiser, a chain of three files (audio.gd makes
  the last). synth.gd: building blocks at 22,050 Hz (`osc`, `noise`, `lp`/`hp`/`bp` with `circular` for loops,
  `env`, `fade`, `mix`, `times`, `drive`, `crush`, `wander`, `loopify`) and shared generators (`engine`: a periodic
  firing-pulse engine, `harmonics`, `noise_loop`, `blip`, `melody`, `thump`, `tap`, `_drops`). `make(name, loop)`
  calls the recipe of that name, rolls off the top (12 dB/octave from 4.8 kHz) and under 25 Hz, normalises to
  -1 dBFS. synth_machines.gd: engines, tyres, aircraft, weapons and combat. synth_world.gd: the city, on foot,
  the interface, and the music's instruments (`mus_*`). Loops are built periodic (whole cycles, filters run round
  the loop) or crossfaded (`loopify`).
- `scripts/soundscape.gd` - what the city and the player sound like, read every frame (zones every 0.2 s): rain
  (muffled indoors, gone under the deck, dripping there), thunder after the sky's lightning (the shaders' 7 s slot
  hash, redone in 32-bit floats), wind with height, the city drone by district (`CITY`), the sea (water share
  round the player), and positional loops at the nearest neon light, steam vent, night market, noodle counter,
  hologram and the dam; footsteps on the hero's heel strikes (`STEPS`, wet, floor or metal), jump, landing, the
  lift and tube (a jump in position), using things; the phone, computer, poker and housing board by watching
  their state; `Game.message` -> `MESSAGES` (else a toast blip). The world filter: indoors, under the deck, in a
  cockpit, paused. To add an ambience zone: a loop in SOUNDS and its level in `_zones` (`levels`, `places`).
- `scripts/machines.gd` - vehicles and combat, read every frame: engines from archetypes (`ENGINES`, picked by
  recipe `kind` in `KINDS`) pitched by a fake rev counter through `gears`, tyre roll, wet spray, squeal while
  sliding, wind, rain on the roof, landing thuds, knocks, doors and canopies; aircraft HOVER turbine, JET roar,
  boost, airbrake, stall buffet, mode clunk; pass-by hums on the nearest four traffic vehicles (doppler from
  their closing speed) and one distant air-traffic whine; combat by watching weapons.gd's mounts (rounds,
  missiles, hits, flares, jams), the player's airframe (hull, shield), combat.gd's lock, target and splash, the
  machines and missiles in flight; explosions by weapons.gd's `exploded` signal (far ones late and low).
- `scripts/music.gd` - a generative, original score from the synth's `mus_*` instruments on six players of its
  own: A minor pads walking the `CHORDS` table by `NEXT`, sparse arpeggio, sub bass, bells, and for driving,
  flight and combat a pulse and drums. `STATES` (calm, drive, flight, combat, home, menu) set tempo and layer
  levels, which crossfade; add a state there and in `_state`.

## Rules for the look (do not break these)
- Every 3D surface uses `ps1.gdshader` through `world.mat()`. No StandardMaterial3D.
- Environment textures are 64x64; character and plain-colour textures are 32x32.
  Nothing larger than 64x64. Nearest filtering. No mipmaps, except building faces and roofs
  (`Tex._finish_far`): without them a skyline of lit windows sparkles and glares.
- Go easy on self-lit pixels. Lit windows are about one in five, the shader shows them at
  `glow` (0.85) and eases that down with distance. A city that is all light reads as noise.
- Texture alpha 0 means "self-lit pixel". Use it for windows, screens, stripes.
- No Godot light nodes. In the ward, lights are entries in `world.add_light()` (max 96, and
  the shader's `MAX_LIGHTS` must match), applied per vertex. Props and neon signs use the
  first 64; street lamps use the rest. Characters only read the first 64 (`light_cap` meta).
- Outside the ward lights are local: `island._light()` adds to an unlimited pool and each
  chunk's materials receive only the nearest ones. The driven vehicle and the player's body
  are re-lit from that pool four times a second (`mats` meta).
- The smog colour is `World.FOG`; the sky's horizon uses the same value. Change them together.
- Large meshes must be subdivided (about every 2 m; `world.box` does this) or lighting
  and texture swim look wrong up close.
- Texture swim is deliberately mild (`affine = 0.3` in the shader). Full strength (1.0)
  was tiring in first person.
- New static scenery goes through `detail.gd`'s batches (ward) or `island._box` (rest of
  the island), not one node per object; only things the player must collide with get their
  own node in the ward, and island collision is one body per chunk.
- Keep props low-poly (under ~100 triangles). Characters (the street character and the
  player's body) are the exception: a 95k
  triangle model shown at full detail, with smooth animation, no vertex wobble and a
  brighter base light (set in `world._spawn_npcs`). Coarse LODs and stepped animation
  were tried and looked broken.
- The 3D view stays at 320x240. HUD text is drawn at window resolution on top.
- Terrain (terrain.gd) is the one exception to "about every 2 m": it uses a 4 m grid, and its
  materials lower `affine` (0.15 to 0.2) so the larger ground triangles do not swim.
- Ground materials (road, paving, deck tiles) carry `wet` (vfx.gd); a new ground texture should be added to
  vfx.gd's list in `_sort_materials`. Effects added to the frame (holograms, beams, glows) stay faint: they
  must not raise a view's mean brightness (check before/after with `LOWLIGHT_VFX=off`).
- No flashes faster than about 3 a second over large parts of the screen; flicker stays on small signs.
- Raised roads keep grades at 10% or less: car.gd follows the floor's slope and lowers the
  tilted body (`_climb_rate`, `_sag`) but is only tested up to that. Slopes now pull on cars:
  LOOP 9 (the bus) climbs 8.5% at 13.5 of its 14 m/s and stalls from a standstill at about 22 degrees.

## Rules for the sound (do not break these)
- Everything is synthesised in code (synth*.gd): no audio files in the repo, nothing sampled or copied from a game,
  film or song; the music is generated from its own tables and must not imitate any existing tune.
- Lo-fi: 22,050 Hz mono sources, simple synthesis, every sound rolled off above about 5 kHz. Nothing shrill: no
  sustained pure high tones; alarms pulse (under 3 a second).
- Mix targets, measured on the master before its fader: ambience bed about -30 to -24 dBFS RMS, the player's engine
  at cruise -20 to -16, music -28 to -22 (well under the effects), interface blips -22 to -16 peak and short, weapons
  and explosions the loudest (-12 to -8 short-term RMS); peaks under -1 dBFS (the limiter only catches extremes).
- At most 24 voices (`audio.VOICES`); players are pooled and made once; no per-frame allocation in the readers.
- Nothing sudden: loops ease in and out, the mix fades in at start and after a pause, menus duck the world.
- Loops close without a click (check the seam with /home/claude/stests/analyse.py).
- Read the world, do not change it. Hooks in other files are kept to: world.gd (makes the node), main.gd
  (`attach_ui`, pad keys for the volume rows), weapons.gd (`exploded` signal), computer.gd (SOUND row), game.gd
  (`audio` levels).

## Air combat (how to extend)
- A weapon: an entry in weapons.gd `WEAPONS` of kind gun, missile or decoy; give it to a craft in its recipe's
  `weapons` (or a machine's `guns`). A new kind needs a branch in `fire` and its own flying function.
- A mount on something new (a ground vehicle, the player): `weapons.make_mount(node, muzzle, loadout, team)`,
  then `weapons.fire(mount, name, aim)`; add the node to combat.gd's `_refresh_targets` if it can be hit.
- An enemy: an entry in bogey.gd `BOGEYS` and its `PARTS` (keep under ~150 triangles, glow parts for the neon).
- An encounter: an entry in combat.gd `ENCOUNTERS`; `unlock` is the number of contracts won before it is offered.
- Keep it opt-in and machines-only: nothing spawns without a contract or the test hook; the world is never in
  `targets`; rounds stop on geometry. No flashes over large parts of the screen (hit flash is the frame edge only).

## Conventions
- Interactable objects are StaticBody3D with two metas: `prompt` (Callable -> String)
  and `action` (Callable). The player raycast finds them.
- No `class_name`; scripts reference each other with `preload`.
- World generation uses fixed RNG seeds (world, detail, island and facades each have their
  own) so the island is identical every run and adding to one does not reshuffle another.
- Game state lives only in `Game`. Add new stats there and to save/load.
- Roads must stay drivable by the slowest vehicle: grades at most 10% (bus keeps over 90% of its top speed),
  changes of grade eased (a crest that drops away faster than ROAD_LAUNCH, 9 m/s at the car's speed, throws
  cars off it), banks at most 35 degrees and only where cars ride them at speed.
- Land and sea: ask `world.terrain_at(p)` (0 on the city's land, the Heights' ground, NAN over
  water), `world.ground_at(p)` (that or a road deck, whichever is nearer p.y), `world.on_ground_area(p)`
  and `world.safe_ground(p)` (where a vehicle may be left). Do not test `island.land` for "is this
  the sea": the Heights are land too.

## Testing without a screen
`LOWLIGHT_SHOT=/tmp/out.png LOWLIGHT_CAM="x,y,z,yaw" godot --path . --rendering-driver opengl3`
saves a frame after 60 frames and quits. `LOWLIGHT_PC=1` opens the computer, `LOWLIGHT_PC=jobs` / `poker` open those modules and
`LOWLIGHT_PAD=1` shows pad prompts and help line from the start,
`LOWLIGHT_PHONE=1` pulls up the phone (`LOWLIGHT_PHONE=garage` / `map` for its GARAGE / MAP app),
`LOWLIGHT_DRIVE=n` starts in vehicle n (add `LOWLIGHT_ALT=30` to start the hover car in the air,
`LOWLIGHT_VIEW=chase` for its outside view, `LOWLIGHT_JOB=1` to start with a contract; on foot, `LOWLIGHT_VIEW=first` gives first person and `LOWLIGHT_LOOK="x,z"` faces a point). `LOWLIGHT_TURN=degrees` turns the player's body
(0 faces the camera) and `LOWLIGHT_CLIP="walk,0.3"` freezes it at one moment of a clip. Camera yaw + 90 is the compass heading; the Spire is at about (126, 126) and the penthouse floor at (209, 60, 98).
Scripted tests that deliver parcels or pay the lease write the save file; delete it afterwards.
A ground vehicle that ends up in the sea is put back on its last safe road after 1.5 s
(`island._rescue_vehicle`). Run headless driving tests with `--fixed-fps 60` so each frame is one physics tick.
`LOWLIGHT_FIGHT=drones|interceptors|gunship|n` starts in JET mode in the air (HALCYON over the sea east of
the city, or the aircraft LOWLIGHT_DRIVE picks) with that encounter, or a mixed swarm of n, ahead. Scripted
tests and render scripts for air combat are in /home/claude/atests (pilot.gd autopilot, survive.gd, contract.gd).
`LOWLIGHT_VFX=off` builds no effects (vfx.gd), for before/after pictures; `LOWLIGHT_VFX="steam,holo"` leaves
out the named ones (wet, neon, steam, holo, search, strobe, vehicle, screen).
The Crown's deck is at y = 12 (`LOWLIGHT_CAM="112,12.1,126,0"` stands on it beside the Spire; `LOWLIGHT_ALT=12.3`
puts a ground car on it). Its ramps: "crown north ramp" from the street at (112, -75) up x = 112 to the deck at
(112, 77), and "crown west ramp" from (-47, 168) along z = 168 to (105, 168). Ground lifts stand at (116.6, 162.1),
(191.4, 145.9) and (88.6, 117.9); the feature plaza is the block at (126, 154).
The avenues (avenues.gd): the boulevard runs from (-56, -78) by (20, -100), (92, -100), (136, -82) and (157, -38)
into the roundabout at (182, 14) (island radius 14, ring to 26); crescent round (14, 140) at radius 24 with the park
inside; plaza octagon round (-112, 56). `LOWLIGHT_CAM="60,1.7,-99,0" LOWLIGHT_LOOK="120,-96"` looks down the boulevard.
The Heights: summit pad (-584, 90, -184); switchback foot (first turn) (-358, 5, -315), legs at x = -380
to -584 every 34 m between z = -315 and -200; causeway joins the ring's west side near (-258, 14, -22),
lands at (-312, 5, -138); dam crest x = -600, z -160..-66 at 37 m; channel from (-580, 26.5, -112) to
the apron (-313, 1.5, -103); village and terminal round (-318, 5, -240); radio mast (-462, 58, -62).
`LOWLIGHT_AUDIO=off` makes no audio node and no players. Sound tests are in /home/claude/stests: export.gd writes every
sound to stests/sounds/ and analyse.py reports level, centroid, top-end share, DC and loop seams with a spectrogram
sheet; scene.gd runs scripted scenes in real time (SCENE=street|market|penthouse|supercar|bus|takeoff|dogfight|ui,
SOLO=bus,... to hear some buses only) and records the master with `audio.start_recording()`; mix.py measures the
captures; tests.gd (MODE=foot|drive|fly|fight|soak|off|save, `--fixed-fps 60`) checks errors, the voice cap,
pooled players, script time and the saved levels. Headless, the dummy audio driver mixes in real time, so a
recording only fills when the game runs without `--fixed-fps`.
