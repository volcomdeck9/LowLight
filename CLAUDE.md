# LOWLIGHT (working title)

Single-player life sim in a neon sci-fi dystopia. The picture is clean, in the spirit of Shenmue-era console games
with more modern textures (the user's call, 29 Nov 2026 evening): low-poly shapes, smooth filtered textures, no pixel
treatment. It began as a PS1-style game; file and shader names still say so.
Engine: Godot 4.4+ (developed against 4.5), GDScript. Read DESIGN.md for what is built and GAMEPLAY.md for the agreed
gameplay direction (the loop, tiers, factions, heat, reprint, systems, build order).

## Run
Open the folder in Godot and press F5. The title screen (CONTINUE, NEW GAME, SETTINGS, QUIT) comes up over the city first;
in play all settings are on the phone's SETTINGS app. M (pad: hold Back) turns the music off or on anywhere. Controls: WASD, Shift, Space, E, Esc, G smoke (pad D-pad down, on foot); C switches
view (third/first person on foot, outside/cockpit in the aircraft, chase/driver's seat in every road car but the KESTREL and DUNE RAT). Hold Alt (pad: hold R-stick click) on foot for free
look: the camera moves, he keeps his heading and walking direction; let go and it eases back behind him (off with a gun out). Tab pulls up the phone
(on foot): W/S select, E or Enter choose, Esc back, Tab puts it away.
Gamepad (any standard pad, used alongside keyboard and mouse): left stick move/steer, right stick
look (on foot), RT/LT gas/brake (driving and HOVER read only the triggers, actions `drive_gas` / `drive_brake`; the stick no longer throttles; on foot RT still walks forward when no gun is out, LT does not walk backwards), A or RB jump/handbrake/climb, LB or stick click
run/descend, X use, Y view, D-pad up or Back phone, Start free mouse. In menus: D-pad (or left-stick
flick) select, A choose, B back, LB/RB next module, X pay lease, Start deal/draw; on STATUS, Y (I) invert-Y,
Back (O) JET assist.
Aircraft (HALCYON, PETREL, ARCLIGHT, HALBERD, SCYTHE, HARROW) fly in two modes; R-stick click or F switches between them in the air.
| | pad | keys |
|---|---|---|
| HOVER | L-stick steer, R-stick look (springs back; car.gd `_look`, also in road cars, chase and seat view), RT/LT thrust, RB up, LB down, hold A (or L3) drift, on the ground or in the air (unified layout, 30 Nov evening: A is the slide button in cars and hover cars alike, the bumpers are the third axis in both flying modes) | W/S thrust, A/D turn, Space up, Shift down, hold Left Ctrl drift |
| JET (the layout before the twin-stick trial; the user asked for it back on 30 Nov) | L-stick pitch (pull back = nose up) and roll, RT faster, LT slower and airbrake, LB/RB yaw, A or L3 boost, R-stick look | W/S pitch, A/D roll, Q/E yaw, Shift faster, Ctrl slower/airbrake, Space boost |
| weapons (both modes, airborne) | B gun (hold), X missile, D-pad down flares, D-pad left/right next target | LMB or J gun, RMB or K missile, X flares, R next target |
On foot with a gun (bought on the phone's ARMS app; outdoors only): D-pad left / Q draws and holsters, RT / LMB or J fires,
LT / RMB or K aims, B / R reloads, D-pad right / F picks the next gun. While a gun is out the triggers no longer walk
(`walk_forward` / `walk_back` read the stick and keys only); holstered, everything is as before.
Y / C switches view in both. In the air X and (in JET) E do not ask to get out (`main._weapon_hands`).

## Layout
- `project.godot` - window is 1280x960 to start, resizable, stretch aspect "expand": the canvas is never smaller than 1280x960 and widens
  (or deepens) to the screen's shape, so every menu laid out for 1280x960 fits and centres. The 3D view renders at the window's own
  pixels, at most `MAX_VIEW_H` (1440) tall, with 4x MSAA, and follows every resize (main.gd `_fit_view`). DISPLAY in the settings
  (`Game.fullscreen`, saved, default full screen; main.gd `apply_display`, skipped headless, for pictures and on the Deck).
- `scenes/main.tscn` - one Control node. Everything else is built in code.
- `scripts/main.gd` - SubViewport setup, HUD, input routing, debug hooks. `_pad_key` is the one place a pad button becomes the
  key a menu (computer, phone) expects; `Game.using_pad` follows the last device used (`_note_device`).
- `scripts/title.gd` - the title screen over the live city at start (skipped under LOWLIGHT_SHOT or headless unless
  LOWLIGHT_TITLE=1): CONTINUE, NEW GAME (asks twice; `Game.reset_game`, save, reload the scene, `skip_once` skips the
  title once; settings, cheats and learned tips are kept), SETTINGS, QUIT. Pauses the game; main.gd forwards keys (pads as keys, Start = Enter).
- `scripts/settings.gd` - the settings rows (music switch, music and master volume, invert Y, JET assist, LIGHTING, DISPLAY) shared by the
  title screen and the phone; add a setting here and both show it. Each change saves.
- `scripts/music.gd` - the music player: the user's tracks in `audio/music/<mood>/`, chosen by place (see Sound).
- `scripts/sfx.gd` - sound effects (main.gd's child Sfx): menus, footsteps, guns, hits, blasts, the player's engine (see Sound).
- `scripts/feel.gd` - (17 Dec 2026, the polish pass) game feel (main.gd's child Feel): camera shake and pad rumble. It
  listens like sfx.gd: car.gd's `bumped` (m/s lost in one tick past BUMP_SIGNAL 2.5, at most one per BUMP_GAP) and
  `landed` (m/s into the ground) on the vehicle he drives, plays their sounds ("car_bump", "car_crash", "car_land"),
  holds a light rumble through a slide and on open ground, keeps a faint tremble near top speed, and feels his own
  guns (weapons.gd `fired`, team 0), blasts near the camera (`exploded`) and any drop in Game.health. Shake is trauma
  applied as the current camera's h_offset / v_offset (no camera script changes; LOWLIGHT_SHOT pictures never shift).
  `kick(trauma, weak, strong, time)` from anywhere. Settings CONTROLLER RUMBLE (`Game.rumble_on`) and CAMERA SHAKE
  (`Game.shake_on`), both saved. The ground and hover chase camera widens with speed (car.gd CHASE_FOV 65 + CHASE_FOV_RUSH
  11 x speed squared, as flight.gd does in JET). The SETTINGS lists (phone and title) scroll, SET_ROWS 9 at once.
- `scripts/game.gd` - autoload `Game`: clock (a day is about 24 real minutes, `MINUTES_PER_SECOND` 1; no 02:00 cutoff:
  an empty energy bar for EXHAUST_GRACE game minutes passes you out), credits (the wallet: lost on a reprint) and `bank`
  (safe; `deposit` / `withdraw` with the phone's BANK_FEE, `pay_bill` takes wallet then bank: rent and debt), `health`
  (the body on foot: player.gd falls past HARD_FALL hurt it, LETHAL_FALL 22 m/s kills; `hurt`, heals HEAL_RATE) and the
  REPRINT (`reprint(cause)`: wallet and cargo lost, jobs fail, REPRINT_FEE, signal `reprinted`; main.gd `_on_reprinted`
  fades in at story spot "reprint_wake", the penthouse if no clinic is built; CHEATS: UNKILLABLE ON FOOT, DIE), `base`
  (the slum start: NEW GAME sets "squat": you wake at story spot "squat_bed", no rent; the Harbour Tower doors offer
  the lease for LEASE_DEPOSIT, `sign_lease` -> "penthouse". With no save at all, and for old saves, it is "penthouse",
  so the test hooks still start upstairs; `LOWLIGHT_START=squat` tries the slum start), hunger, energy, rent, courier rank and
  fees, the express clock, the lease buy-out (the goal), save file, and the input table
  `BINDINGS` (key and pad inputs per action). `Game.prompt_key(action)` names the control for
  the device in use ("E" or "X"); use it for any text that mentions a key.
- `scripts/world.gd` - generates Tallow Ward (the four by four blocks around the origin), its
  props and lights, and runs the courier work: quotes, the three offers on the computer,
  terminals, drop points, the target marker and beam. `APT` is the penthouse floor.
  `summon_vehicle(car)` puts a parked vehicle in a lane of the land street nearest the player (`_summon_from`), but a
  landing pad comes first (4 Dec 2026; the user: at the penthouse the car came to the street): `_pad_near` gives the
  penthouse pad while he is within PAD_PULL (26 m) of it at its level, an upper.gd tower pad within PAD_NEAR (9 m), or
  the HARROW's hangar ring (HANGAR 07's floor and 6 m round it); anything that flies or a road car that can hover
  (`hover_able`; never a boat) is set down there, and a parked vehicle on that pad (the HALCYON on the penthouse's) is
  sent to the street first (if that fails, the summon goes to the street). Test: /home/claude/htests/summon.gd.
- `scripts/contracts.gd` - (1 Dec 2026) the contract framework's first layer (GAMEPLAY.md "one verb, many flavours"):
  `FLAVOURS` (mail, medical, evidence, corp, street, run: label, side, pay `mult`, `rep`, `weight`, `min_rep`). world.gd
  `quote(from, drop, flavour)` prices a courier job by distance x mult x `rep_bonus(side)`; offers and terminal jobs pick
  a flavour from their own RNG (`_job_rng`, `Contracts.pick`, tipped by reputation). `Game.deliver_parcel` adds the
  STYLE pay (drift points scored while carrying, `Game.note_style` from car.gd, up to STYLE_CAP of the fee) and the
  side's reputation (`Game.add_rep`: its rival loses a third; a new standing word is announced). The JOBS rows show
  the flavour and side; the HUD line names it.
- `scripts/heat.gd` - (1 Dec 2026) heat and pursuit, first pass: `world.heat`. `Game.heat` {law, street} 0..5 (saved;
  `add_heat`, `heat_level`, cools HEAT_COOL a game minute, HIDE_MULT faster indoors, never while a pursuit is on you;
  sleeping halves it, and at RAID_AT 3+ a raid takes half the wallet; BANK app rows PAY LAW FINES / PAY STREET TRIBUTE,
  FINE_PER_LEVEL a level). Crimes: guns fired on foot in the open outside a pest contract or practice (SHOT_HEAT, up to
  2), hot cargo (Street-side contract flavours) scanned by patrol drones (SCAN_EVERY / SCAN_CHANCE: Law +1), evidence
  runs (Street +1). Pursuit: Law 2+ while flying above PURSUIT_ALT spawns WAVES through combat.gd `spawn` with
  `combat.pursuit` set (downing one: Law +0.5; they peel away under heat 1). No ground pursuit yet. HUD heat bars.
  Driving a ground vehicle (`driving()`: on its wheels, not an aircraft, boat or road car in HOVER), Law 2+ sends patrol
  cars (below) and no one on foot from either side (`_ground` skips while driving; on foot it is as before).
- `scripts/patrol.gd` - (5 Dec 2026; the user: cars only for now, no foot interaction; corps that suck the life out of
  everyone) `world.heat.patrol`: the corps' driverless BAILIFF units (vehicles.gd `bailiff()`: the MERIDIAN's frame,
  graphite, no cabin, violet trim, a roof bar pulsing slowly violet to white; not in `all()`, so not in the fleet,
  GARAGE or LOWLIGHT_DRIVE; own `seed`). heat.gd `_patrol` asks for UNITS[level] at Law 2+, keeps what is out at Law 1,
  sends them home under 1. A pool of POOL car.gd vehicles built on first need (own RNG, after the city: nothing moves),
  hidden and PROCESS_MODE_DISABLED when off. car.gd `ai` {throttle, steer, handbrake} drives a car with nobody in it
  (read where the pad is read when `driver` is null; such a car never rests). The brain: `trail` (his vehicle's floor
  points every TRAIL_STEP m, ids `_trail_base` + index) is where they come on (`_trail_spot`: RESPAWN_BACK m back, out of
  the camera's frustum or hidden from it) and what they follow (`_target`: point to point, skipping ahead to one in clear
  view; slowing for a bend ahead); within DIRECT_R with three clear rays they cut straight at him and where he is going;
  `_feel` (three nose rays) steers off walls; brake and handbrake for sharp turns; stuck -> back out; BOX_R: beside him
  stopped they hold. Too far (RECYCLE_FAR), blind (RECYCLE_UNSEEN) or stuck three times, and out of view, a unit comes
  back on his trail, unless they have lost him (`_lost`: no unit saw him for LOST_AFTER; no new units either, until one
  sees him again or the heat rises), then it is taken off. `seeing()` keeps heat.gd's heat from cooling. Busted: under
  BUST_SPEED with a unit within BUST_R for BUST_TIME: a fine of Game.FINE_PER_LEVEL a level (rounded up; wallet, bank,
  the rest to debt), Law 0, the units leave. Ramming one: Law RAM_HEAT. On foot they hold where they are. A reprint
  clears them (`clear`). CHEATS +1 LAW HEAT, CLEAR HEAT. Tip "patrol" (driving with units chasing).
  Tests outside the repo: /home/claude/ptests/patrol.gd (headless `--fixed-fps 60 -s`, LOWLIGHT_DRIVE=1, LOWLIGHT_NPCS=off,
  LOWLIGHT_CAM="725,0,-280,0"; STAGE=straight (come on behind out of view, catch him stopped, bust, leave), corner (follow
  his trail round a ward corner), lose (moved out of reach: heat cools, units go); PATROL TEST: OK), shot.gd (a picture,
  works on older builds too). Not done: street-side (gang) cars, the tow drone, spotter drones, EMP, road barriers,
  traffic lights, the bounty on the holograms; units do not use traffic.gd's lanes or obey anything; they only follow
  where he drove.
- `scripts/home.gd` - the player's penthouse on Harbour Tower (block `Island.HOME`, floor at
  60 m): room, glass wall, balcony, landing pad for HALCYON, furniture, bed, computer, fridge,
  courier uplink, lift (to the tower's street door) and tube (to Tallow Ward). Positions are
  relative to `world.APT`. `world.indoors()` says where it does not rain.
  Corner glass (5 Dec 2026; the user: his favourite room because the glass uses the city, wants it panoramic): the
  north wall is glass from x = N_WIN[0] (0) over a 0.95 m sill (the desk sits under it), the south wall from S_WIN[0] (1)
  to the floor, both up to HEAD 3.1 (`_side_wall`: head, sill, mullion, transom, invisible pane); island.gd
  `_home_tower` cuts its cladding to match (layout dump: only that island batch and the penthouse's meshes change).
  The shell is the housing's 512 px plaster and boards laid in the world (`_laid`: world_uv from interior_tex.gd
  `metres`); the old 64 px painters still run for their draws. `_shade`: housing/shade.gd's contact shadows and corner
  strips from a hand-made wall record (corner glass as holes) and furniture footprints.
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
- `scripts/sea.gd` + `shaders/sea.gdshader` - the sea (30 Nov 2026; in main since 1 Dec): built by island.gd `_sea()`
  and kept as `world.island.sea` (the old scrolling texture is still painted and dropped for its RNG draws; the
  collision box under the surface is unchanged). One camera-following grid (about 23,000 triangles, 2/4/8 m cells out
  to 200 m, flat beyond; snapped to 8 m so no vertex swims). Four sine waves (`WAVES` in sea.gd = `WAVE_*` in the
  shader: change both) on the script's own clock (`time` -> `sea_time`), calmed to a quarter against the land.
  Queries: `height_at(xz)`, `normal_at(xz)` (the drawn surface, now), `shore_dist(xz)` (metres to land, up to 32),
  `LEVEL`, `ripple(pos, strength)` (eight live rings, drawn only), `sheet(state)` (the same water for another level
  surface: the Heights' reservoir), `set_state` (swell height, 1 = normal). Baked maps over the 2304 m square (2048 until piece 3) at
  `MAP_ORIGIN`: the shore map (1024 px; land = `world.terrain_at` or a StaticBody3D under 2.6 m, so piers, pylons
  and the causeway count, AnimatableBody3D boats do not; baked three physics ticks after the world is built, about 2 to 5 s, then kept in
  user://texcache/sea/ until one of `STAMP_FILES` changes) and the light map (512 px, every light in the island pool
  and the ward's list, plus one warm glow per building noted by groundfloor.gd, by height, standing in for its lit
  windows; rebuilt each run in milliseconds). The shader: fresnel between black water and the sky's
  horizon, the light map smeared along the sight line into reflections (6 samples on LIGHTING LOW, 10 on HIGH, plus
  sharp streaks from the six per-pixel lights on HIGH), six short wind ripples (plain sines bent and gusted by one soft
  noise: a normal-map texture read as cracked paving, do not bring one back), rain rings within 38 m, foam within about
  4 m of land, and the city's smog (same maths and `fog_color`, but thinned to 30% on the mirrored share so the far sea
  carries the horizon's glow and the sea meets the sky at a visible line). The sea may be brighter than the old flat one. A district added outside the map's square
  needs `MAP_ORIGIN` / `MAP_SIZE` widened; new land anywhere needs its script in `STAMP_FILES` or the cached shore
  map goes stale. `LOWLIGHT_SEA_STATS=1` prints the bake times.
  1 Dec 2026 (boats-drive): each wave is Stokes-shaped, sin - sharp * cos(2x) (WAVES[4] = WAVE_SHARP: narrow crests,
  flat troughs, mean level unchanged), heights up a little (MAX_AMP 0.43); whitecaps on the sharp crests (`crest_foam`,
  gusted streaks, out to 150 m); `hull(key, pos, bow, half_len, half_beam, speed)` marks a hull for this frame and the
  shader (`hull_a` / `hull_b`, the 8 nearest the camera) foams its waterline and draws its wake (centre wash and the
  Kelvin V arms, longer with speed); `glitter` breaks the light columns into sharp glints near the eye.
- `scripts/roads.gd` - raised and sloped roads from a route table (`all()`, then `Highways.routes()`
  appended): the expressway ring offshore at 14 m (since 30 Nov 2026 a 3+3 highway, 25 m: plan.gd
  HW_WIDTH / HW_LANES, `lane_w` 3.5, `median` 1.0; a rounded polygon, `RING_POINTS`, corner radii
  115-260 m, tightest bend about 100 m, bank 7 degrees; the harbour bridge is the straight through its
  two towers), its harbour bridge and the slip roads up from coastal streets. A route is control points
  (Vector3) plus width, lanes, pylon and lamp spacing and options: `climb` spreads the height into one
  eased grade, `merge` runs the end alongside an earlier route and tapers it away, `diverge` is its
  mirror (the start grows out of an earlier route's edge and peels away: how branches leave as exits),
  `taper` (metres alongside, default MERGE_LENGTH 60), `grade` (heights from the control points' y,
  NAN = no say, straight in distance between them and rounded over VCURVE 40 m; alongside a
  merge/diverge run, and while still running within 1 m of that route, it takes that route's height
  exactly), `lane_w` + `median` (lanes laid out from the middle: two solid lines either side of the
  median, dashed between lanes, solid edge lines; a line that no longer fits where the deck narrows
  just ends: lane drops and tapers read right), `flat_ends` ([start, end]: no bank where another route
  carries on end to end), `towers` adds cable-stayed towers. Barriers between decks at the same level
  are left out automatically. A route's own control points next to a merge/diverge run are moved onto
  where the run really starts or ends (`_settle`), so give them roughly, not exactly.
  The old slip roads and the Heights causeway (`legacy`): planned against the old 11 m ring
  (`LEGACY_RING`, never built) exactly as before, then cut where they first come within SPLICE_MARGIN of
  the new ring (less SPLICE_LEAD sections) and given a redrawn tail into a merge beside it (`_splice`;
  a cubic in height from the old height and grade). Every section up to the cut is the old one, so the
  island, its seawall openings and the Heights' graded ground do not move (cuts are all at 10 m or
  higher, over water). Do not edit LEGACY_RING.
  Supports are planned in `plan()` (`_plan_pylons`): one column under a deck up to 14 m wide, two
  (BENT_HALF) under wider ones, with a crosshead; where a lower deck runs under the spot the bent
  straddles it (legs step out along the crosshead to stand STRADDLE_CLEAR beyond that deck's barrier,
  up to STRADDLE_REACH beyond the edge; otherwise the bent is left out). The same goes for a district's
  street (any outlands district with `on_road(p, pad)`; the Saltflats have one): no column within
  STREET_PAD + half a column of a carriageway. Districts plan after the roads, so the supports are planned
  again, once, the first time `pylon_spots()` or `build()` is called (`_settle_pylons`); a roads-only test
  (no world) gets the street-blind plan.
  `all()` appends `Highways.routes()`, then `Highways.kiln_routes()` (piece 2), then `KilnRoutes.routes()`.
  No column stands inside Kiln Stack's Midline footprint (any cell `plan.mid_block` says is decked: the decks' own
  columns carry them) or within KILN_COL_R + 0.5 + half a pier + 0.5 of a `plan.kiln_columns()` spot (`_kept` =
  `_street` or `_kiln`). Applies in roads-only tests too.
  Queries: `deck_height` (follows the tilt), `on_deck`, `blocks_street` (used by `summon_vehicle`),
  `lane_pose(route, s, across, forward)` (where a vehicle sits), `nearest_section`, `pylon_spots()`
  ([Vector2 xz, radius] for every column and tower leg, ready after plan(); the districts keep clear of
  them), `lane_offsets(spec)` (static: each lane's middle in metres from the centre line, left first).
  Road audit (2 Dec 2026): `pylon_phase` shifts a route's support spacing (the Crown ramps: every 28 m, mid-block, never
  in a crossing under them); where a deck on land rises past SKIRT, `_deck` closes the opening under it with an
  abutment wall (a car on the street under a ramp used to drive in and jam where the headroom ran out). Banks ease in
  and out more slowly (BANK_SMOOTH 6, BANK_EASE 55 m) and two flat stretches nearer than BANK_GAP are joined, so no lane
  rises and falls fast enough to launch a car under 55 m/s (it was 44-46 on the ring). A `grade` route's free ends keep
  their own heights (the rounding used to sink a sloped end: the knot loop sat 0.35 m under the spur it carries on).
  Graded runs stamp the terrain `firm` (terrain.gd): their flat middle is never averaged with another stamp's shoulder.
  Road audit round 2 (2 Dec 2026): a spliced slip-road tail sheds its climb's grade as a parabola that holds a car at
  SPLICE_CREST (62 m/s): the cut moves back down the climb and the merge run starts up to SPLICE_SHIFT sections further
  along the ring (they launched cars at 41-49 m/s). `round_runs` (grade routes): the profile's corners are complete
  before a merge/diverge run (the run used to cut the rounding in half: a grade kink); with a run at both ends
  (`_bridge_runs`, the knot flyover) the profile between them is laid out as sag, straight and crest (RUN_CREST 58).
  `lead_in`: a route that carries straight on from another stays level for its first rounding's reach (`vcurves`
  [first, last] rounding lengths). `_join_ends`: routes joined end to end share the heading at the join (no crack, no
  barrier ends in the lane). `sample`: a route's section spacing (the Kiln helices 1.5 m: coarse sections twisted their
  sloping deck quads into creases the car felt as one-tick bumps). Check: /home/claude/roadtests/crest.gd (roads only,
  every lane's crest launch speed, lane grade, grade kinks; CREST OK below 55 m/s fails).
  Road audit round 3 (3 Dec 2026): `foot_flat` (metres; a `climb` option): the whole climb starts that much later, the
  deck held at the foot's height (-0.08, under the street, so not drawn) until then: the four legacy slip roads, set so
  no deck point on land is above 0.01 (heights only: their line, the seawall gaps and `blocks_street` do not move; the
  splice then lengthens the tail, so the merge runs start further along the ring). `eases` [foot, top] (a `climb`
  option, `_ease2`): rounding lengths of their own; the Crown ramps [14, 34] (top crest 44.5 -> 59.8 m/s, 9.4%).
  `vsmooth` {len, from, to}: heights between two control points become their running mean over `len` m (`_vsmooth`,
  the window shrinking toward both ends): the Heights road's switchback (heights.gd SMOOTH 34; 41.5 -> 81.6 m/s).
  The junctions (4 Dec 2026): `one_way` (all lanes run along s; with `lane_w` they sit side by side about `lane_shift`,
  dashed between, solid edges: `_laid_markings`) and `join_half` {route, at "end" | "start", side}: the route's last or
  first control point goes on the middle of one half of another (earlier) route's first cross-section, with a point
  JOIN_LEAD m back along its heading (`_join_half`), so a one-way ramp half the width meets one side of a two-way
  highway's start edge to edge.
- `scripts/expansion/highways.gd` - the new highways, plain roads.gd route entries (`routes()`):
  - THE JUNCTIONS (4 Dec 2026; the user: cars vanished and the joins made no sense for how they moved). The east
    bridge, north bridge, kiln link and south spur used to grow out of their parent's edge as two-way roads: one
    direction ran head on into the parent's near carriageway and the other had to cross it. Now each starts at a
    junction point (EAST_J; NB_J, the old sweep's end; LINK_J, LINK_J_AT points along its bend; south_routes.gd SPUR_J)
    where two one-way 3-lane ramps (12.5 m, lane_shift -0.5 so their lanes line up with the highway's) meet its two halves
    by `join_half`: "<name> off" `diverge`s from the parent's carriageway that runs the right way and turns right onto
    the highway's outbound half; "<name> on" leaves the inbound half, turns right and `merge`s into that same carriageway
    further on (east bridge, north bridge, south spur: all at 14 m, no flyover). The kiln link lies west of the spur:
    its ON merges into the spur's western (southbound) edge where the link used to leave it, and its OFF leaves the
    spur's eastern (northbound) edge, holds about 11 m while the spur falls toward its portal, crosses over it with
    6.6 m between decks (z ~ -230..-270) and meets the link's eastern half. `east_ramps()` (in `routes()` right after
    the bridge: the flats west ramp now diverges from "east bridge off") and `kiln_ramps()` (roads.gd `all()` after
    `kiln_routes()`). gantries.gd PLACES signs the ramps off. Checks: /home/claude/jtests (dump.gd + plot.py top-down
    maps; check.py grade, crest launch per edge lane, least gap between decks; probe.gd boots the world and walks every
    lane in 1 m steps for floor steps and solids: PROBE OK on every new route, the ring, the spur and the loop).
  - "east bridge" (3+3, 25 m): from EAST_J (402, 0) east at 14 m (plan.MIDLINE), lands on the Saltflats near
    x = 420 and climbs (3%) to 18 over the Knot's centre, ends at (620, 18, 79). (Until 4 Dec it diverged from the
    ring's east side going north, z 190 to 100, and made an 80 m quarter turn: "east bridge off" does that now.)
  - "arterial south stub" (3+3): carries straight on from the bridge (collinear join), a 75 m sweep to
    the south and down (8.6% at most) to the "flats south" portal (690, 0, 300), facing south.
  - "north spur stub" (22 m, 3+3 at 3.3 m): from the "flats north" portal (600, 0, -300) up (9%) to 27
    by z = 22, south over the centre, narrowing to 12 m by (590, 27, 110).
  - "knot loop" (12 m): carries straight on from the spur: a 270-degree loop (centre (540, 130), radius
    50) down to about 8 under the centre heading east, then down to the "flats knot east" portal
    (720, 0, 90), facing east.
  - "knot flyover" (12 m): diverges from the bridge's north edge at x = 455..500, a 56 m left sweep to
    north, merges into the spur's west side at z = -58..-108. Bridge to spur and back.
  - "flats west ramp" (9 m): diverges from the inside of the bridge's quarter turn on a 60 m circle,
    crosses the Perimeter Loop's west side at 7.4 m (headroom 5.6 m), turns south at 34 m radius beside
    it (the portal is only 9 m east of the Loop's carriageway, so the turn cannot be wider), touches
    the ground at z = 103, north of the street on z = 120, and runs on under the street surface to the
    "flats west" portal (470, 0, 160), facing south (9.6% at most). Between z = 103 and the portal
    street's start (z = 142) cars drive on the district's own ground.
  Over the Knot's centre, about (590, 75), four levels stack: ground 0, the loop's run east at 8-9,
  the bridge/arterial at 18, the spur at 27 (least headroom anywhere 7.8 m). Each ramp's last span runs
  along its portal's heading and its last 22 m (LANDING) are level at -0.08, so it meets the street
  flush. `THROUGH` names the routes the arterial traffic runs along.
  Piece 2 (Kiln):
  - Kiln's portals (plan.KILN_PORTALS) give the heading a street LEAVES the district along (the opposite of
    plan.PORTALS' convention, where the heading is the way you drive off the ramp). Piece 2's routes arrive the
    other way: their last spans lie on the portal street's line and end at the portal (`_into`).
  - "north bridge" (3+3, 25 m): diverges from the ring's north side (outer edge) going east, run 60 m over
    x -96..-33 (z about -250..-265, on the end of the ring's NW corner); a 147 m left sweep (centre (-63.3, -408.4))
    round to heading 18, a 55 m straight on the line of Kiln's deck street u = 0, narrowing to 16 m
    (KILN_STREET: the third lanes end) over its last 45 m; level at 14 throughout; ends at "kiln mid south"
    (93.03, 14, -415.44). 273 m.
  - "kiln link" (3+3, 25 m): diverges from the north spur stub's west side going north (run z -112..-157, just past
    where the knot flyover merges in), leaves it at about 11 m, 156 m straight NNW over the Saltflats' north-west
    corner and the seawall, a 240 m left bend (centre (303.7, -254.7)) over the water and over the causeway
    (headroom about 10 m), 50 m straight on Kiln's deck street v = 0, narrowing to 16 m; climbs gently (under 1%)
    back to 14; ends at "kiln mid east" (330.21, 14, -498.2). 499 m. Its last ~90 m are over Kiln's land (u 200..290)
    above the ground street v = 0: its bents there straddle that street once kiln.gd answers `on_road`.
  - "kiln causeway" (2+2, 14 m, lane_w 3.4, median 0.4: a double centre line like the Saltflats' streets): starts
    under the Saltflats' x = 600 street at z = -318, runs out through the seawall (z -338) level, a left bend of 80 m
    (centre (520, -345.15), 0 to -114 degrees) and a right bend of 80 m (centre (454.92, -491.31), 66 to 108) back onto
    the line of Kiln's ground street v = 48, then down; deck 2.0 m over the water (the sea is at -0.45), no pylons
    (the sides run down to the sea: an embankment), warm lamps, bank 4; 10 m level at -0.08 before
    "kiln ground east" (391.46, 0, -427.82). 286 m. (A single bend would be about 40 m radius: the portal street's
    line passes only 22 m north of the bridgehead.)
  - `KILN_THROUGH`: [["north bridge"], ["kiln link"]] (no longer used by traffic: `TRAFFIC` lists every network route).
    Since 4 Dec the north bridge starts at NB_J (the end of its old sweep, 55 m from the portal) and the kiln link at
    LINK_J (its bend's third point, 11.3 m); their old starts are the ramps' (see THE JUNCTIONS).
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
- `scripts/expansion/` - the world expansion (30 Nov 2026, after the first playtest; the user chose new land over
  stretching the city's grid). `plan.gd` holds the shared numbers every piece reads: footprints of the new districts,
  highway widths (HW_WIDTH 25, 3+3 lanes), the stacked levels (SUMP 0, MIDLINE 14, SKYLINE 30: the lower a level, the
  poorer it is), CLEAR headroom 5.5 m, MAX_GRADE 0.10, AIRSPACE (3000 since 4 Dec 2026; island.gd keeps its own copy, change both), the Knot, and `PORTALS`
  (where a highway ramp foot meets a district street: position and heading). `outlands.gd` is the one registry world.gd
  talks to (`world.outlands`): `plan` / `build` / `light` in world.gd's `_ready` order, and `land_at`, `deck_at`,
  `covers`, `safe_at`, which world.gd's `terrain_at`, `ground_at` and `safe_ground` consult after the city and the
  Heights. A new district is a script listed in `outlands._make()` with that interface and its own RNG.
  Pieces: 1 (30 Nov) the 3+3 ring, east bridge, the Knot and the Saltflats; 2 Kiln Stack (three tiers) and the north
  spur on to it; 3 Southshore, the Downs, the arterial and the south spur; 4 wide avenues through downtown (`scripts/downtown.gd`, above).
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
  Piece 2: `PORTAL_STREETS` "flats north" now runs from (600, -306) to (600, -345), out through the seawall; its bridgehead
  barriers and lamp are gone (only "flats south" keeps them). `_seawall` leaves out every wall segment (parapet,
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
- Piece 3 (1 Dec 2026): SOUTHSHORE, THE DOWNS, THE SOUTH ARTERIAL and THE SOUTH SPUR. Decisions: plan.gd's old
  footprints (a strip at z ~490 and the Downs at (-520, 430)) lay on four of boats.gd's loops (both SKIMMERs, the
  BARGEHAND, a WARDEN), which a route leaves out when land or a column comes near, so the town moved south of the
  BARGEHAND's loop (north coast z ~726) and the Downs went behind it (south), not west; the highways keep every column
  out of the loops (`clear_of`) and span them. All seven boats still run (land.gd prints "boats: 7 of 7").
  - `scripts/expansion/south_routes.gd` - the routes (roads.gd `all()` appends `routes()` last):
    "south spur" (3+3, 25 m) diverges from the ring's SW corner going south-east on its outer edge (the side the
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
    `THROUGH` [["south spur"]] (the Downs road has no traffic): its own traffic chain (world.gd runs KILN_THROUGH + SouthRoutes.THROUGH); the
    arterial joins highways.gd `THROUGH` (the east bridge, the stub and the south arterial: one chain end to end).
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
- `scripts/story/west_shore.gd` - the start: Kiln's natural west shore round local (u -290, v 8), in its own frame (x along
  the shore, z to sea; `coast_z`). Nell Harrow's shack on blocks and stilts (cot, stove and pot (eat 4 cr), mending bench
  and stool (sit), shelves, radio (on/off), chalk board, hurricane lamp, a plank door that swings), the squat lean-to
  (mattress: Game.sleep with lie_down; camp stove 2 cr, stash, jacket, Nell's note, bulb), the shore nets (racks,
  skiff, gutting table, catch crates, brazier and its seat, sodium pole) and a rickety jetty (sit at the end, notice).
  `nets_action` (Callable) is the nets' hook for fishing. kiln.gd leaves out its coast wall and boulders inside KEEP;
  the site's own invisible wall stands a metre out, open onto the jetty. `covers` = the two rooms. Spots: nell_shack,
  squat, squat_bed (NEW GAME wakes here), shore_nets, jetty_end, nell_cot, nell_stove, nell_door, brazier,
  gutting_table, boat. Checks: /home/claude/stests_west_shore/use.gd, multi.sh (pictures).
- `scripts/story/pike.gd` (+ `pike_kit.gd`: bevelled-box/plate/cylinder batches and the small painted textures) - Sgt.
  Pike's flat: a street door covering one shopfront bay of the Midline building on block (-3, 0)'s north face (local
  about (-110.6, 9.5), found from kiln_deck_build.gd's bay rule), teleporting to the one-bedroom at interior slot 6 (own
  light list; its steady lights also in the island pool). Uses: sofa, TV, lights, coffee, leftovers, bed (lie_down),
  flavour reads, and four clues that set Game.social["story"]["pike_clue_cash|phone|ledger|roan"] (all four:
  "pike_bent_known"). sites.gd `covers` (and world.gd `indoors`) count its interior as indoors. Spots: pike_flat,
  pike_door, pike_sofa, pike_bed, pike_kitchen. Check: /home/claude/stests_pike/check.gd.
- `scripts/story/roan.gd` (+ `roan_kit.gd`: triangle/chamfered-box/prism/ring/rope batches) - Roan Shale's boat, a ~13 m
  converted trawler moored on Kiln East Quay at local v about -55 (site frame from kiln.gd `coast_r`; KEEP the quay strip),
  bobbing (`hull` node, visual only), and the quay by it (bollards and lines, lamp post, fuel pump, bench, crates, drums,
  nets, harbour light). Walkable: gangplank over the quay wall (kiln.gd's invisible coast wall is cut 1.2 m wide there,
  `_open_wall`), aft deck, cabin (bunk, galley, crates, floor hatch over a hidden compartment, guitar) and wheelhouse
  (helm, radio, chart table). Uses: gangplank, cabin door, helm (`helm_action`: the sea-runs hook), radio, charts, bunk
  (Game.sleep; `bunk_ok` for Roan's say-so), galley (5 cr), hatch, guitar, cargo, bench (sit), pump. Spots: roan_boat,
  east_quay, helm, bunk, gangplank_top, galley, chart_table, cabin, quay_bench, quay_pump. Check: /home/claude/stests_roan/use.gd.
- `scripts/story/market.gd` (+ `market_tex.gd`: ice, fish, chalk board, camera feeds, cards, ledger, notes, beads, rug)
  - the KILN NIGHT MARKET's story places, drawn in Kiln's local frame into its own batches (lights in the island pool):
  the walk-in NOODLE BAR on block (-1, 0)'s v = 0 face (counter, seven stools to sit on, kitchen of pots under a hood,
  menu boards, a back door that swings), TALLY's BOOTH through the bead curtain beside it (horseshoe bench, card table,
  ledger, cash box, burners, safe, lane feeds) and NELL's FISH STALL in the lane behind. Uses: eat at the counter,
  sit (stools, booth, guest stool), ledger pages, Tally's table opens the deck's POKER, fish skewer (FISH_COST), reads.
  KEEP covers both; kiln_ground.gd builds the kit pieces under it into nothing (`_kept`), so no RNG moves. Spots:
  noodle_bar, noodle_stool_a/b, noodle_cook, tally_booth, booth_guest, booth_side, booth_door, market_stall,
  market_lane, bar_front. Check: /home/claude/stests_market/use.gd (MARKET TEST: OK, prints Kiln ground's RNG state).
- `scripts/traffic.gd` - scenery traffic on raised roads (rewritten 4 Dec 2026, the junctions; the user: cars "just
  disappear and reappear" and the joins made no sense for the way cars moved). ONE network (`world.Traffic`) over the
  ring, highways.gd `TRAFFIC` and south_routes.gd `TRAFFIC`; MultiMesh instances (car and lorry, body plus lamp meshes)
  as before. Lanes from roads.gd `lane_offsets` at their absolute offsets (a lane that no longer fits where a deck
  narrows, FIT, is left before it ends); two-way routes keep right, `one_way` routes run all lanes along s; speed bands by
  rank (LANE_SPEED, innermost fastest; lorries keep to the slow lane). Cars follow the next car in their lane (buckets
  sorted each tick, `lead_of`), brake for the player's vehicle, change lanes with a gap check (LC_AHEAD / LC_BEHIND;
  after SQUEEZE s stopped they push in) and are handed on, drifting from where they were to the new line over BLEND_TIME:
  END TO END (`end_link`: a lane's end within MATCH of another lane's start, same heading: the bridge into the arterial, a
  ramp onto one half of a highway, a highway's half onto a ramp), DIVERGE (`divs`: a one-way route that `diverge`s from a
  network route takes cars from the lane beside it at the end of its run; cars decide EXIT_P, DECIDE m before, and move
  over), MERGE (`mers`: a one-way route that `merge`s hands cars into the lane beside it from the start of its run,
  rolling MERGE_ROLL m, when `_merge_clear` finds a speed-scaled gap; others queue), DEAD ENDS (a portal: the car runs on
  RUNOFF m along the street, stops in a queue, and once the camera cannot see it (`_seen`: frustum and UNSEEN m) comes back
  on a lane start nothing feeds (`starts_free`, `dead_spawn`) when that start is out of sight and clear). No hidden
  stretches: nothing appears or vanishes in view. Eight invisible StaticBody3D boxes follow the vehicles nearest the
  player; one held up beside the player's car for WEDGE_TIME drives on through it without its box (`_unwedge`).
  `LOWLIGHT_TRAFFIC_STATS=1` prints every link. About 240 vehicles; ~1.7 ms a frame headless (was ~1.3).
  Tests outside the repo: /home/claude/jtests (traffic_run.gd: headless `--fixed-fps 60 -s`, SECONDS, EYE/AT aim the
  camera; fails on a car seen to jump on screen or stuck over 10 s; TRAFFIC RUN: OK).
  Bodies (5 Dec 2026; the user: "turn all the cars into our models ... colors I don't have. Don't swap any super
  cars"): every vehicle is one of fleet_kit.gd's SCENERY models (light ones for cars, BRUNT / CARRIER / LOOP 9 for the
  slow-lane heavy share, weighted), with its own length (`vhalf`, used for following and gaps) and a paint from
  `FleetKit.paints()`; drawn by a fleet_kit.gd Drawer: the full model within NEAR_MODEL (65 m) of the camera, beyond
  it traffic_mesh.gd's saloon or van in the model's size and paint with lamp boxes. The collision boxes take the model's
  size. Far bodies: `scripts/traffic_mesh.gd` builds a saloon (286 triangles: swept
  section, raked glasshouse with a B-pillar, mirrors, grille, 8-sided wheels with hubs) and a box lorry (560: cab with
  windscreen and mirrors, ribbed box, chassis, tank, six wheels); vertex colour white takes the instance paint. The
  same script draws island.gd's air-traffic pods (`pod`, `pod_lamps`). Front faces wind clockwise (island._box's rule).
- `scripts/fleet_kit.gd` - (5 Dec 2026) the fleet's road cars as scenery for traffic and parked cars. `SCENERY`
  (MERIDIAN, MARSHAL, PIP, BASTION, RIDGE, BRUNT, CARRIER, LOOP 9: weight, heavy), `PARKED` (all but LOOP 9 and the CARRIER),
  `NOT_SCENERY` (the super cars VESPER GT, LANCE, STRIX; the bike and buggy; never used). `paints()`: CANDIDATES at least
  PAINT_GAP from every vehicles.gd paint and two-tone. `model(world, name, lit)` builds the recipe through car.gd (white
  paint, no cabin, no hover kit; `build_raw`, `Shim`), swaps its wheels for car_shape.gd `wheel_lite` (12 sides), and
  merges it per material into two meshes: "paint" (car.gd meta `paint_mats`: the skin and paint materials, tinted by a
  MultiMesh instance colour) and "plain"; lamps lit (traffic) or at car.gd's parked glow. About 3,200-5,500 triangles a
  model, ~0.1 s each, cached for the run (one set of textures per model, whatever the paint). `Drawer`: per model a near
  pair of MultiMeshes and a far cheap body (traffic_mesh.gd, plus lamp boxes when lit), packed each `begin` / `add` /
  `finish`; `mats` lists every material for relighting. No shared RNG.
- `scripts/fleet_parked.gd` - (5 Dec 2026) `world` child "ParkedCars": draws boulevards.gd `parked_cars` through a
  Drawer (model within NEAR 55 m, cheap body to FAR 450 m, redrawn when the camera moves MOVE 3 m) and relights the
  models from the island pool. Story cars (Miren's, the Clinkers') are their own props and unchanged.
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
- `scripts/player.gd` - player controller with a third-person camera (default) and a
  first-person one, interaction raycast, getting in and out of vehicles. Free look (`free_look` held): `look()` turns
  `free_yaw` instead of the body (full circle in third person, FREE_NECK in first), `_free_tick` eases it back.
  Momentum on foot (1 Dec 2026): horizontal speed eases toward the stick's ask (ACCEL 18 up, DECEL 30 down or turning
  back, AIR_ACCEL 4 in the air, so a running jump keeps its speed); clips and their rate follow the speed he really
  moves at (sprint above SPRINT_CLIP_FROM 2.9 m/s, walk below), and coasting to a stop he faces the way he slides
  (`_travel_heading`). The third-person boom pulls in at once for a wall and eases back out (BOOM_OUT, `boom_reach`).
- `scripts/hero.gd` - the player's stand-in body (`models/hero.scn`): idle, walk, run, sprint and
  jump clips (running plays "sprint": the user's Mixamo Sprint, 1 Dec 2026, natural pace about 6 m/s, player.gd SPRINT 6.2; "run" is kept for the jump's height and as the
  fallback; with a gun out he runs at ARMED_RUN 4.4 with the gun run clips), turned to face the way he moves, plus the gesture clips below (`has`, `once`). Feet on the floor
  (`_plant`, a SkeletonModifier3D run before the arm posing): each clip's height (`ground`) eases over the pose
  blend instead of snapping (since the 29 Nov swap every clip is stored standing on the floor), while on
  the floor no foot goes under it, coming down the feet meet the floor first (`floor_gap` from player.gd), and
  during a change between clips of different heights the feet alone set the height. player.gd sets `grounded`
  and lets the jump clip play its landing out when he stands still. Test: /home/claude/jtests/trans.gd
  (per-phase lowest foot and biggest one-tick hip step). Drawn like the
  street characters. Carries the cigarette (`show_cig`, moved to the RightHand bone each frame; drawn about
  twice life size so it reads at a distance).
- Gestures (player.gd): `perform(clip, then, lock, spot, from, time)` plays one; with no such clip in hero.scn
  the action just happens, so a missing clip never breaks anything. An interactable opts in with metas:
  `gesture` (clip), `gesture_time`, `gesture_first` (play, then run the action: the bed), `gesture_spot`
  (Vector4 feet + heading: lie on the bed) and `gesture_from` (negative = from the end). Wired: sit_idle
  (seated), typing / phone (held while the computer / phone is up, `hold_pose` from main.gd), lie_down (bed),
  fridge, eat (counters), interact (terminals, drops, cigarette machines), rail_lean (standing still at
  something waist-high, `_at_rail`), idle_look / idle_stretch / idle_chill (now and then when still), hard_landing
  (landing faster than HARD_FALL), smoke, turn_left / turn_right (setting off
  more than TURN_FROM behind). His walk and idle are the Male Locomotion pack's (4 Dec 2026, the user; tools/import_anims.gd
  `-- --force walk,idle`; the old ones are kept as walk_prev / idle_prev). CHEATS OUTFIT 1-10: hero.gd `LOOKS`
  ([outfit, head, face] from the street people's pack for his m_pants body), `apply_look`, `Game.hero_look` (saved).
  sit_ledge is imported but used by nothing (walk_rain, the hunched head-down walk, was removed from hero.scn on 29 Nov). Weapon clips (Mixamo, Y Bot):
  pistol_idle / aim / fire / walk / run / draw / holster / reload and the same eight for rifle_, played under the
  posed arms by foot.gd `body()` (pistol_holster, "Lower Pistol", does not move the hand and is unused). Clips come from
  tools/import_anims.gd; sources: ActionForge (CC0) and Mixamo, on the Y Bot.
- Smoking: `Game.cigs` (saved), `Game.buy_cigs` / `take_cig`, the "smoke" action (G, pad D-pad down; on foot
  only, the same button is flares in the air). `player.smoke()` lights one for SMOKE_TIME (or puts it out);
  smoke puffs go through `world.vfx.steam.puff`. No effect on stats.
- `scripts/cig_machines.gd` - the cigarette machines (13): ward noodle stall, Harbour Tower lobby, one by each
  usable market counter. Placed after the world is built at the first clear spot from a fixed list (physics
  overlap test, no RNG draws), so nothing else moves.
- Fishing (30 Nov 2026, experimental branch; the user asked for fishing in the spirit of Nivalis, all of it invented):
  - `scripts/fishing.gd` - `world.fishing`: the mode. On foot, rod owned, at open water's edge (`world.terrain_at` NAN
    ahead; the Heights reservoir is fresh water), "use" starts it. States ready -> charge (hold `fish_reel`) -> flight
    (the float's arc) -> wait (nibbles, then a bite; rumble) -> bite (strike window, wider with a better rod) -> fight ->
    card. The fight: `tension` (hold reel to raise it, fish surges by behaviour steady/darting/diving/thrashing, lean the
    left stick against the run), snap over max for a moment, slack throws the hook, `progress` full lands it. Water height
    in one place (`_water_y`: `island.sea.height_at` when the sea has it, else SEA_Y). Habitat from the cast point
    (harbour, open, sump, fresh), night/dusk/day and rain bias the pick; HOTSPOTS (fixed list, a few lit per night by a hash
    of the day) raise rare odds. Own RNG (`LOWLIGHT_FISH_SEED`). Gestures fishing_idle / fishing_cast / fishing_reel are
    played if hero.scn has them (not yet: the user will download Mixamo clips), else a still pose.
  - `scripts/fish_data.gd` - `SPECIES` (24, four habitats, one legend each) and `JUNK`; the journal, kiosk, card and mesh
    all follow from it. `scripts/fish_mesh.gd` - a low-poly fish per species (lofted profile, flat fins, 256 x 128 skin),
    cached; `outline(id)` for 2D. `scripts/fishing_ui.gd` - the fight gauge, the catch card (fish on a small stage) and
    the kiosk menu (RODS, BAIT, SELL). `scripts/tackle.gd` - the tackle kiosks (five, waterfront sites, first clear spot by
    an overlap test, no RNG draws); tip "tackle".
  - State `Game.fishing` (rod tiers 1-3, bait, cooler of 10, journal, totals; old saves load defaults). Actions
    `fish_reel` (RT / A, Space / LMB) and `fish_quit` (B, Esc). Phone: FISH app (JOURNAL, COOLER: eat one), CHEATS GIVE
    ROD + BAIT, INSTANT BITE (`bite`), FILL FISH JOURNAL. Tips: fishing, strike, fight, tackle, journal.
  - Test hooks: `LOWLIGHT_FISH=1` (on the west dock quay, rod ready), `=wait`, `=bite`, `=fight`, `=card`, `=menu`,
    `=kiosk`; `LOWLIGHT_FISH_ID=<species>`. Bot fights: /home/claude/fishtests/fights.gd (BOT=good|none|hold, IDS, RUNS,
    ROD; headless `--fixed-fps 60 -s`), saveload.gd (STEP=write|read|old), lineup.gd (fish meshes), shot.sh.
  - Not done: noodle counters do not buy fish; no fishing animations yet.
- `scripts/boats.gd` - `world.boats` (30 Nov 2026, experimental branch; the user asked for "a few futuristic boats"): four
  invented designs built in code (since the 1 Dec rebuild with boat_kit.gd, see below): SKIMMER hydrofoil water taxi,
  BARGEHAND crewless container barge, NETWINCH night trawler, WARDEN patrol hydrofoil (`KINDS`: size, speed, colours).
  Seven boats on ellipse loops (`ROUTES`); `_clear_route` checks every route at start (open water with room either side,
  no highway column, no deck too low for the mast) and leaves a failing one out. They ride `island.sea.height_at` (pitch
  and roll from four points; hydrofoils lift 0.75 m and ride flatter), leave spray puffs and `sea.ripple` near the camera,
  carry their own lamps in their material light lists (`_relight`, 4x a second, plus the nearest city lights), and are
  AnimatableBody3D boxes (cars hit them; the barge can be landed on). Made after fishing in world.gd; own numbers only.
  Hooks: `LOWLIGHT_BOAT_T=0..1`, `LOWLIGHT_BOAT_HOLD=1`, `LOWLIGHT_BOAT_STATS=1`. Tests: /home/claude/boattests (probe.gd
  water map, run.gd 60 s run, shot.sh pictures). Boat lamps light the water: each boat in range sends its own lamps (`world_lamps`) to sea.gd
  `lamps(key, list)`; the 6 nearest the camera (LAMPS, LAMP_RANGE) go to sea.gdshader `boat_lp`/`boat_lc` (a pool round
  the hull and a mirrored streak, both LIGHTING settings). Running lights are 7 cm (mast 9 cm).
  KINDS also has ZEPHRAN GT (`_zephran`, 1 Dec 2026): an invented 80s offshore wedge in the VESPER's colours (oxblood,
  cyan flank glow lines, red tail bars, raked faceted screen, louvred engine deck, fins and wing); marina only, no route.
  Every boat in range also marks `sea.hull` each tick (foam ring and wake in sea.gdshader).
  Boat rebuild (1 Dec 2026, branch boat-models; the road cars' standard): every boat is built with `scripts/boat_kit.gd`
  (one instance per boat; triangles per material key with their own normals, wound clockwise from the normal given,
  planar UVs in `metres` per tile unless a part passes its own): `hull` lofts `HULL_FORM` stations on a Catmull-Rom
  curve (deadrise V, one spray rail, a chine ledge, flared topsides, the forefoot raked back of the stem, transom and a
  blunt bow filled, cambered deck, bulwark inside and cap; creases are doubled points, `skin` shades the rest
  smoothly; UVs are a side elevation: u along the length, v height from `v_top` to `v_bot`), `house` builds a cabin
  from its plan (walls leaning in or out per edge, bands of paint and framed recessed glass panes, a visor roof,
  optional inside faces so a helm view sees a wall, `skip` leaves an edge open), plus `prism`, `cbox`, `box` (one
  texture per face: containers), `cyl`, `tube`, `dome`, `torus`, `pane`; `at` / `side_x` / `side_line` read the
  lofted hull back (deck height, the side at a height) to put fittings on it. boats.gd's `LOOK` holds each design's
  hull options, superstructure colours, deck style, rust and registration seed. `scripts/boat_tex.gd`: 512 px
  textures from fixed seeds in a static cache: `hull` (side elevation: antifouling under y 0, boot stripe, grime line,
  sheer stripe following the sheer, rub marks, scuffs, rust weeping from `rust_at` on the work boats, a registration
  and a stencil plate in invented script, draft marks; the WARDEN's raked slash), `deck` (tread, grit, mat; 2 m a
  tile), `plate` (superstructure panels, screws, rain streaks, rust), `glass` (smoked; `lit` warm, self-lit). No RNG
  draws from shared generators (layout dump identical but for the boats). Triangles: SKIMMER ~4,000, BARGEHAND ~4,800,
  NETWINCH ~4,900, WARDEN ~3,900, ZEPHRAN ~3,700. KINDS sizes, collision boxes, HANDLING, routes and berths unchanged;
  the BARGEHAND's sensor mast moved from z 16 to 15 (its head sits just behind the helm eye); the ZEPHRAN helm eye is
  2.1 (was 1.9, low over the dash); the NETWINCH wheelhouse floor is d + 1.75 (eye unchanged).
  - `tools/boatroom.gd` - pictures of boats.gd's boats on their own (no city): `OUT=/tmp/b.png BOATS=all
    VIEW=3q,rear,side,front,top,low,helm TILE=640,400 COLS=4 STATS=1 xvfb-run -a godot --path . --rendering-driver
    opengl3 -s tools/boatroom.gd` (STATS prints triangles and build time; `low` looks up at the hull from under the
    waterline; `helm` is boat_drive.gd's HELM eye; WATER=1 draws a dark plane at the waterline).
    Tests outside the repo: /home/claude/boat-models-tests (drive.gd: headless `--fixed-fps 60 -s`, LOWLIGHT_MARINA=zephran,
    starts from the berth, throttle 10 s, power slide 3 s, astern 4 s, prints TRACE lines: before and after the rebuild
    identical; layout_dump_boats.gd leaves the boats out; marina_shots.sh).
- Boats you drive (1 Dec 2026, branch boats-drive; the user: "put them in a dock i can warp to ... i want to be able to
  drive boats"):
  - `scripts/marina.gd` - `world.marina`, made after boats.gd: floating pontoons off Kiln's east quay at local v MOOR_V
    (-108, north of Roan's boat), in a coast frame `F` (x along the quay, z out to sea): spine, four pairs of fingers,
    T-head, guide piles, cleats, low sodium lamps (island pool), a lightbox sign; one StaticBody3D in group "sea_float"
    (sea.gd's shore map leaves floating things out: no foam sheet across the marina; marina.gd is in STAMP_FILES). Kiln's invisible 6 m wall is cut 3.2 m wide at
    the gangway (`_open_wall`). Moors one boat_drive.gd craft per BERTHS row (ZEPHRAN x2, SKIMMER, WARDEN, NETWINCH,
    BARGEHAND on the T-head). `map_marks` (MARINA), `warp(player)` (CHEATS: WARP TO MARINA; at the helm of a boat the
    boat comes too, to open water off the head; in a car it says GET OUT FIRST). Hooks: `LOWLIGHT_MARINA=1` (on the
    spine), `=<kind>` (at that boat's helm), `LOWLIGHT_MARINA_STATS=1` (frame, water check, berths). No RNG draws.
  - The Saltflats marina (4 Dec 2026; the user: "add a marina over there too"): marina.gd `setup(world, "flats")` builds the
    same pontoons on the Saltflats' east quay (the quay top is the same 0.35) at z = FLATS_Z -30, between the gantry
    crane at z -75 and the SALTFLATS QUAY drop, frame from saltflats.gd `edge` (`_flats_frame`; out is +x), the flats'
    invisible wall cut at the gangway, its own boats (BERTHS_FLATS: two SKIMMERs, two ZEPHRAN GTs, a WARDEN, a NETWINCH,
    the BARGEHAND on the head; boats.gd looks from 100 + FLATS_INDEX 20 + i). `world.marina_flats`, made right after
    `world.marina`; FLATS MARINA on the MAP, CHEATS WARP TO FLATS MARINA. LOWLIGHT_MARINA_STATS prints both.
  - `scripts/boat_drive.gd` - one drivable boat: a CharacterBody3D that takes boats.gd's meshes (`_make`) into `shell`
    and speaks car.gd's duck-typed vehicle interface (enter, leave, can_exit, exit_point, kmh, speed, vel, slip,
    drift_points, flyer false) plus `boat = true` (island.gd skips the salvage drone, sfx.gd plays the "boat" engine:
    car_engine_0 low, `engine_voice` per hull; tips.gd wants "boat" / "boat_slide"). Same actions as the cars: left
    stick steer, RT throttle, LT water brake / astern, A (`jump`) power slide (grip x SLIDE_GRIP, yaw x SLIDE_YAW;
    long slides score like drifts), use to take the helm or step off (only alongside something to stand on, nearly
    stopped: `_step_off`; otherwise the usual "Land and stop" message). `HANDLING` per kind (top, accel, turn, grip,
    foil `rise`, planing `plane` trim, voice). Rides `sea.height_at` at four points (heavy hulls follow slowly), lifts
    and trims with speed, leans into turns; only `shell` tilts. The collision box starts BOX_LIFT above the
    waterline (never the sea bed; the island's sea-bed body is a collision exception too). Chase camera with R-stick
    look; the view button gives the helm view (`HELM` eye per kind, a camera in `shell` so it rolls with the hull;
    the BARGEHAND's is its sensor mast; `roofed` ones draw no rain). Stepping off where it cannot says `exit_hint`
    (player.gd asks any vehicle that has it). `open_water(near)` finds the nearest water the hull floats clear in
    (phone WARP TO WAYPOINT at the helm goes there, never onto land); on land for AGROUND_TIME it is towed back
    (`_check_aground`). Moored (never driven off, or left within 2.5 m of its berth) it surges and swings on its lines
    (`_moored`). Spray (vfx steam) at bow and stern, ripples, `sea.hull` foam. Relit by boats.gd `_relight`.
    Its meshes stop drawing past FAR_DRAW (650 m; 15-20 materials a boat).
    Test: /home/claude/bdtests/drive.gd (headless `--fixed-fps 60 -s`, LOWLIGHT_MARINA=zephran: throttle, slide,
    reverse, step off onto the spine).
  - Tips: boat_board (the moored boats), boat, boat_view (helm view), boat_slide.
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
- `scripts/car.gd` - builds and drives one vehicle from a recipe: body and canopy skinned
  from cross-section tables (shapes from car_shape.gd, textures from vehicle_tex.gd), shared neon trim, chase camera. Ground cars keep momentum
  (`vel`) separate from heading; forward drive is `_drive`: the recipe's `accel` off the line, fading by POWER_FADE
  (0.45, on the square of the share of top speed) toward max_speed (30 Nov: speeds raised, see vehicles.gd); sideways grip drops when the tyres let go (handbrake or a
  hard throw), which is the drift. Sliding, the nose's swing (`spin`) has momentum: it grows at once but is
  slowed or reversed only at SPIN_SHED, and tyres that hook up while it still swings toward the line of travel whip it
  on (SNAP_KICK for SNAP_TIME: the snapback, which can throw the car into a slide the other way). Gripping, steering is
  as before. Slopes (`_grade_pull`, `_traction`, `_speed_cap`, `_holds`, `_roll`,
  `_side_slip`): gravity pulls along the floor, the tyres drive up to the recipe's `hill` grade, uphill top
  speed falls, downhill it may run OVERSPEED over, open ground (`off_road`, `_on_open_ground`) slows it by
  `rough`. Jumps: `_keep_or_launch` snaps over small crests and flies (`_air`, ballistic) where the ground
  falls away faster than LAUNCH_SPEED (ROAD_LAUNCH on roads); `_land` dips the body. Hover flight is in `_fly`. Hover drift (`hover_drift`
  held over HOVER_DRIFT_MIN, ground or air): `_hover_drift` swings the nose harder while the car moves along `travel`,
  which follows the nose at HOVER_DRIFT_GRIP (HOVER_GRIP_BACK once let go), at most HOVER_DRIFT_MAX off it; sliding
  costs speed; scored like the cars (`_hover_score`) but kept in its own best (`Game.best_hover_drift`; Left Ctrl only), rear-pod marks on the ground (`_hover_marks`). Not drifting,
  the hover code runs exactly as before (traces byte-identical). HOVER down is `hover_down` (Shift, LB), not `sprint`; HOVER up is `hover_up` (Space, RB), not `jump`; the drift is A (30 Nov evening; it was RB, with A up). Its textures
  (`car_skin`, `car_glass`, `car_tail`, `car_wheel` in textures.gd) match the mesh's UVs.
- car.gd lamps (1 Dec 2026, `_lamps`, every physics tick and on `leave`): parked, a vehicle's "lamp" parts are dark
  (glow LAMP_GLOW[0]) and its "tail" parts dim; with a driver the headlamps light and throw a beam (a wide, flat cone
  from the nose, BEAM_STRENGTH over BEAM_REACH m, dipped BEAM_DIP), and braking (brake held while rolling forward, or
  the handbrake on the ground) brightens the tail lights and casts red behind (BRAKE_STRENGTH over the shader's
  BRAKE_REACH). Only the driven vehicle writes the globals gr_hl_pos, gr_hl_dir and gr_bl_pos (project.godot); the
  shader (ps1_body.gdshaderinc `lamp_px`) lights every ps1 surface from them on LOW and HIGH alike. No new control.
- car.gd arches and mirrors (30 Nov 2026): `_arch_surround` builds each wheel arch's lip and well tunnel along the
  body's own section (`_body_x(z, y)` reads the wedge ring), so they meet the skin with no gaps; `_mirror` builds a
  stalked door mirror (wedge housing in paint, mirror glass, amber repeater); an extras entry
  `["mirror", housing centre, scale]` puts one each side (the van and the bus).
- car.gd nose cleanup (1 Dec 2026, the user found the raised hoods and bolted-on front details sloppy): the nose's end
  face is body colour (it was black trim, a ragged "bumper"; facet craft keep theirs dark), the sport cars' front
  splitter slab is gone, and road cars' headlamps sit on the skin (`_nose_lamps`): strips let into the nose face when
  it is FACE_LAMPS tall or more (recipe `nose_lamps: 2` for twin clusters, `nose_lamp_y` for their height), else slit
  lamps laid on the bonnet's curve via `_surface_y` (a ray onto the skin's triangles). No bonnet scoops, bull bars,
  grille/air-dam boxes or painted bonnet vents on the road cars any more; keep nose detail flush with the skin.
  A contoured car's nose face is `_round_cap`: the flat cap laid as rings whose normals roll from the skin's lean at the
  rim to straight ahead (CAP_RINGS, CAP_LEAN), so it meets the smooth skin with no hard seam; still flat in space.
  `tools/fit_check.gd` prints how far each loose box part floats over (+) or sinks into (-) the skin.
- `scripts/cabin.gd` - road cars' 3D cabins (30 Nov 2026): `auto(spec)` works each one out from the recipe's glasshouse
  and body (eye 0.55 of the way from the glass's base to the roof, 1.36 m behind the windscreen's base; seat, floor, inner
  width, single-seater under 0.6 m of glass, a raised dash 0.45 m under the eye in tall cabs, view fov 68 and pitch);
  a recipe's own "cabin" dictionary overrides any key, `"no_cabin": true` opts out (KESTREL, DUNE RAT). `build` narrows
  the width to the body's narrowest over the cabin (car.gd `_body_x`), so dash and door cards never poke through the flank. car.gd builds it
  for every non-flyer and sets "cockpit" to its eye; road cars still start in the chase view (Y / C swaps). The body's
  deck is cut away under the glass (`deck_hole`, car_shape.gd `flat_skin`'s `opening`), so from inside the cabin is
  closed by its own door cards, sill shelf, headliner, pillars on the glass edge and a rear bulkhead. Parts: suede dash
  with vents and a lit seam, binnacle, centre stack (switches and the centre screen flush on its face), tunnel, lever,
  knee panel, door cards, contoured bucket seats (`_sweep`), tube steering wheel (`_tube_ring`) on its own pivot that car.gd turns with the front wheels (`steering_wheel`,
  about 140 degrees of lock), mirror, pedals, mats.
  Interior pass (1 Dec 2026, the user: "level up interiors"): the cluster sits under a curved cowl (an arched shell swept
  toward the driver, COWL_STEPS, a lit edge under its lip); the console has a padded armrest with a lit seam, two
  cupholders, a leather gear boot on a bezel and a handbrake on the driver's side; `_fittings` adds a column shroud with
  indicator and wiper stalks and paddles behind the rim, sun visors under the header (only where they sit at least
  VISOR_CLEAR steep above the eye, so not in the bus), a grab handle over the passenger door, seat belts hanging on the
  pillars with buckles, headrest posts, and on each door a pull handle, a map pocket and a lit strip along the armrest.
  Everything double-sided (`_tri`), chamfered boxes (`_cbox`), 256 px textures painted by rule. No random numbers.
  Decals: thin plates (`_plate`) mapped onto `cabin_decals.gd`'s 1024 sheet (one SubViewport drawn once, shared): carbon
  strip, the car's name badge (`Decals.badge(title)`), switch labels, wheel emblem, window switches, headrest chevron,
  speaker grilles, mats, pedals, engine plate, ARC CELL sticker. Two live screens (`cabin_screen.gd`, SubViewports redrawn
  only while the driver looks from the seat): the cluster (rev bars, speed, gear, drift or clock, the car's name) and the
  centre screen (heading tape, time, credits). In the seat view no rain is drawn (main.gd). `LOWLIGHT_VIEW=cabin` starts a
  `LOWLIGHT_DRIVE` car in the seat view; `LOWLIGHT_CABIN_LOOK="yaw,pitch"` turns it (degrees) for pictures.
- `scripts/car_shape.gd` - the 80s wedge look (30 Nov 2026) for every vehicle: bodies lofted straight between
  stations (no smoothing) with a flat-shaded wedge section (undercut sill, sharp character line, tucked upper flank,
  chamfered shoulder, flat deck); wheel wells cut exactly out of the side panels (`flat_skin` clips them in side
  view), lined, with curved arch lips (`arch`: a half ellipse over the axle, ARCH_STEPS segments, ARCH_AX_GAP wider than
  the tyre each side; it was a squared trapezoid until 4 Dec 2026, "lego blocks"; car.gd `_arch_surround` reads any even
  band length; boxy skins side-cut their shoulder ledge below the arches' tops before the deck hole, `cut_top`; the clippers in car_shape.gd and
  car_contour.gd treat a cut as a hole only when it lies wholly inside the piece: the old winding test kept half the
  touched faces whole, so the openings came out as stair steps, the real "lego blocks"); a faceted greenhouse (`greenhouse`: flat glass leaning
  in, black sill and roof-rail frames, body-colour roof where the top runs flat, glass end panels where it does
  not taper); lathed wheels (`wheel_mesh(r, wd, style)`, 24 sides, shared per size and rim style: stepped lip, deep dish,
  five wheel nuts, tyre with shoulders and a sidewall bulge; "spoke" and "turbine" rims are open, 3D spokes or pitched
  blades over a brake disc deep in the barrel, with a caliper on the steering pivot from car.gd). `facet` craft keep their own body section but get this greenhouse. All pods are
  ducted fans (`_nacelle`). No random numbers. Road cars come to about 2,500-2,800 triangles, facet craft ~6,500.
- Boxy bodies (4 Dec 2026; the user found the swollen fenders and drooping beak noses unnatural and pointed at the
  period's 80s Italian wedge sports cars, given a cyberpunk take; original shapes only, never a real car): every
  contoured body is BOXY unless its recipe's contour says `"boxy": false` (car_contour.gd `params`): no fender swell or
  rise, no sunken bonnet, bows held to BOXY_BOW, creases at the floor edge, character line, shoulder and deck edge. A
  road car's shoulder must clear each arch top (2r + 0.05) by BOXY_CLEAR: `Contour.shortfall(spec)` (check it after
  touching a recipe; every road car is at 0 or below). car.gd `_squared` raises every station of a boxy road car to
  SQUARE (0.9) of its widest (blunt, wide nose and chopped tail in plan) and holds the end stations within END_DROP
  of the next (an end face, not a beak); `_tucked` sets each arched wheel's outer face at TUCK (0.95) of the body's
  width at its axle (in the well, flush with the fender, never out like an open-wheeler; visual only). Both write
  spec, so the cabin and trim see the same body. The VESPER was redrawn by hand as the sample (one straight wedge from
  the nose to the windscreen, flat belt, Kamm tail). Flyers, facet craft and open-wheelers (DUNE RAT, LANCE, KESTREL)
  are untouched. Check: /home/claude/boxytests/short.gd (shortfall per car).
  Hard edges (same day, the user: "give some dimensions with panels... hard edges"): a boxy skin is flat-shaded
  (Contour.skin `flat`: face normals), its section is `boxy_ring` (nearly rectangular: short sill chamfer, upright
  flank to the character line, a shoulder ledge stepping in LEDGE, an upright upper flank, a narrow chamfer to a flat
  deck; no bows), its nose face a flat `_cap`, and `_boxy_trim` adds proud black bumper bands at the foot of the nose
  and tail faces and a rocker skirt between the wheels (BUMP_OUT, BUMP_H). cabin.gd adds a suede cowl from the deck's
  edge at the windscreen base down to the dash top (the user saw the road through a gap between dash and bonnet).
  Faceted nose (same day, the user: a few extra panels with angles, the wedge's angularity for few triangles): car.gd
  `_facet_nose` lofts the nose ring forward through NOSE_FACETS sections ([forward, side chamfer, top drop, chin rise]):
  a raked lip, chamfered corners, a chin raked back in trim black (it replaces the nose bumper band), a narrow rim, and
  the flat front face with a black lamp band and lamps let into it (`_facet_front`; `_nose_lamps` is skipped). ~100 triangles.
  Headlamps (same day, the user: the headlights matter): `_headlamps` by the recipe's `lamp_style`: "quad" (default:
  two square lenses a side set back in bright frames on a black bezel band), "popup" (VESPER, STRIX: `_popup_pods`, a
  wedge per side hinged at its back edge, lid flush with the bonnet, swung up POD_OPEN by a tween on `enter` and shut on
  `leave`, `_pop_lamps`; a slim parking strip on the face), "bar" (PIP, CARRIER, LOOP 9, BRUNT: a light bar over black
  louvres). Quad and bar noses use NOSE_FACETS_TALL (a taller face). Amber corner lamps on every style. Not saved, no
  RNG. tools/showroom.gd LAMPS=1 lights them and opens the pods.
  Nose detail (same day, "more detail"): quad lenses carry a projector (dark ring, bright centre) and a split bar, a
  grille of alloy slats and a badge bar between the pairs, a bright lip along the bezel's edges, twin lenses in each
  pop-up pod; `_nose_details`: an alloy splitter lip under the chin, on the chin a plate recess and fog lamps (quad, bar)
  or two framed intake slots (popup), and dark bonnet shut lines laid on the skin in 0.12 m pieces via `_surface_y` (a
  raised panel was tried: its paint material cannot carry the skin texture's stripes, so it read as a patch).
- Road car hover (4 Dec 2026; the user: every car can hover, the wheels folding flat under it like the period film's
  flying car; no jet cockpits): car.gd `hover_able` (every non-flyer with wheels; recipe `"hover": false` opts out).
  `fly_mode` (F / R-stick click) toggles it (`_toggle_hover`: speed carried over, a small pop up); while `hovering`
  the car runs `_fly`'s HOVER mode as the hover cars do (RT/LT thrust, RB up, LB down, A drift; no JET: `jet` is null
  and `_fly` checks it), top speed `air_speed` = HOVER_TOP of the road top, HOVER_LOW of it hovering low over the
  ground (`ground_speed`), the body floating HOVER_LIFT over the road. Pressing it again in the air sets it down
  (`landing`: down at climb speed, then `_end_hover`, wheels back, momentum along the nose). Getting out only on the
  floor and nearly stopped; leaving while hovering ends it. `_fold_wheels`: each wheel pivot turns a quarter about the
  length (outer face down) and moves in 0.75 r and up under the floor (hover_f 0..1, HOVER_FOLD), spins as a turbine,
  and shows a "LiftGlow" disc on its outer face. Never in the old saves (not saved: a car is parked on its wheels).
  island.gd's sea rescue skips a hovering car; main.gd shows HOVER and the altitude and `_car_hover_help`; tips
  `car_hover` (on the road) and `car_hover_land` (hovering; also hover2, hover_drift3). Not done: heat.gd's air
  pursuit and the flight HUD only know aircraft (a hovering road car gets neither), no hover engine sound of its own.
  `HOVER=1` on tools/showroom.gd poses road cars in hover. Test: /home/claude/boxytests/hover.gd (headless; lays its
  own floor, since a headless boot leaves none under the start in this and older builds; on that floor no car moves,
  old builds too, so it checks the toggles, fold and lift, not driving).
- `scripts/car_contour.gd` - contoured bodies (1 Dec 2026; the user wanted "full car contours" on the VESPER's level,
  then on every car). A recipe's `contour` dictionary (every road car and the two wedge hover cars have one; the facet
  craft keep their own) makes car.gd build the body skin here instead of car_shape.gd's wedge: stations joined by a
  Catmull-Rom curve (`loft`, STEP 0.2 m, held inside each pair of stations), a section (`ring`) on the wedge's eight
  key points (so vehicle_tex.gd's bands land as before; v blended between keys) with the runs between them bowed out
  (`sill`, `flank`, `shoulder`, `crown`), creases kept by doubling the floor edge and character line (`crease`,
  `deck_crease`), fenders that swell out (`haunch`) and rise over each wheel (`lift`, over `reach` wheel radii; each
  fender rises at least enough for its shoulder to clear the arch lip by CLEAR: `params` works that out per wheel;
  open-wheeled and flying vehicles get no swell; the `crown` run rises straight up to one dome flat at the centre line,
  since a bow back to zero there made a W of two humps across the bonnet), a bonnet set down between the wings (`valley`, ahead of the glass;
  `rear_valley` behind it), and smooth shading (`skin`: vertex normals from the faces round each point, one outward
  sign for the whole grid by vote). The wheel openings cut every panel they pass through but near-flat tops and
  bottoms, and `half_x` (the width at a height, stopping at the deck edge) is what car.gd's `_body_x` fits the arch
  pieces to; a contoured fender has no paint lip (a crisp cut edge and the well's tunnel), flares keep theirs.
  Nothing here draws random numbers (layout dump: only the parked vehicles' meshes change).
  The glasshouse of a contoured car is car_shape.gd `_curved_greenhouse` (`greenhouse(..., smooth)`): the same bands, lofted
  along a curve (`_curve_loft`), side glass bowed out GLASS_BOW, roof crowned ROOF_CROWN, each band smooth-shaded on its own;
  rear louvres sit on the crown.
- `scripts/vehicle_tex.gd` - vehicle textures: body skin 512 (bands in v that the wedge ring lands on: carbon sill,
  glow pinstripe, flank, character line, shoulder, deck; door and bonnet lines, intake, vents, louvres, stripe,
  band, two-tone `lower`, side markers), glass, tail panel and wheels (styles turbine/dial/mesh/spoke/dish, road
  or knobbly tread) at 256. Painted with fill_rect, own fixed seed; shared ones cached in a static dict. car.gd
  still calls the old 64 px painters on the world's RNG and throws the results away, so the city's random numbers
  do not change (vehicles are built before the rest of the city).
- `tools/showroom.gd` - pictures of vehicles on their own in a few seconds (no city): `OUT=/tmp/c.png CARS=all
  VIEW=3q,rear,side,front,top,wheel TILE=640,400 STATS=1 xvfb-run -a godot --path . --rendering-driver opengl3 -s
  tools/showroom.gd` (STATS prints triangles and build time per vehicle; VIEW=nose is a close look at the nose; VIEW=seat / seatl / seatr the
  driver's eye from cabin.gd, straight and turned 60 degrees). Use it for any vehicle change.
  For vehicle-only changes, `SKIP_VEHICLES=1` on tools/layout_dump.gd leaves the vehicles' meshes out: before and after
  must then match (boats bob, so their y may differ by a few cm).
- `scripts/skid.gd` - shared tyre marks (one MultiMesh) for sliding cars; their smoke is billow puffs in vfx_steam.gd's pool
  (none with the effects off). Its setup still paints the old box-smoke texture it no longer uses: the world RNG draws must stay.
- `scripts/flight.gd` - JET mode for the aircraft (`car.jet`): car.gd's `_fly` calls `step` first, which returns
  false in HOVER (the hover code runs untouched) and flies JET and the disabled fall (DOWN). Full attitude in `att`
  (nose +Z, +X the left wing); the root keeps only the heading, the shell the rest (so the cockpit camera rolls).
  Speed along the nose set by the triggers (`min`/`cruise`/`max`, `boost` on a tank), rates from the stick,
  auto-coordination (`COORD`), assist roll-to-level (`Game.flight_assist`), energy (`GRAVITY_SHARE`,
  `TURN_BLEED`), stall below `min` * STALL_SHARE, crash over CRASH_SPEED (signal `crashed`, back to HOVER),
  chase camera with partial roll (`_cam_bank`: the tilt eases back to level past 90 degrees, so a full roll does not
  flip it; R-stick free look). Tuning: DEFAULTS, overridden per aircraft by the recipe's "jet".
- `scripts/weapons.gd` - every weapon and projectile: the `WEAPONS` table (kinds gun, missile, decoy), mounts
  (`make_mount(owner, muzzle, loadout, team)`: any node can carry one; `fire`, `refill`, `incoming`), tracer
  rounds (one ray at firing says where they stop on the world), homing missiles with smoke trails, flares that
  steal missiles, sparks, explosions and falling wreckage. Pools: one MultiMesh each (rounds through
  `shaders/vfx_streak.gdshader`, lights through vfx_glow, smoke through vfx_puff, missiles and wreckage
  through `world.mat`), written as whole buffers once a tick. Hits come from combat.gd's `targets` list only.
- `scripts/combat.gd` - `world.combat`: the player's airframe per aircraft (hull saved in `Game.hulls` by name via `_note`, shield, mount; recipe `armour`,
  `weapons`, `muzzle`), target pick and cycle, missile lock, lead point and pad aim assist, damage, the disabled
  fall and tow (fee), rearm/repair on the home pad and upper.gd's pads, `ENCOUNTERS` (contracts: title, brief,
  where, groups of [kind, count], pay, unlock), the JOBS offer, spawning near the marker, win/flee/fail,
  `instant` (the test hook), the tower grid machines steer by (`tower_at`), HUD queries (`warnings`, `lead_point`).
- `scripts/foot.gd` - `world.foot`: guns carried on foot. `GUNS` (label, invented maker, price, mag, reload, two_hands, zoom) and
  `SHAPES` (each gun's boxes, now only the fallback, and its first-person `view`). Each gun is drawn from `models/weapons/<id>.res`:
  ten guns (ORDER: wren, maul, tithe, moth, cinder, brace, bellows, lantern, toll, needle) from Quaternius' Ultimate Gun Pack
  (CC0) and, for CINDER, Zsky's Low Poly Weapons Pack V.1 (CC BY 4.0: credit kept in CREDITS.md; any new CC BY asset adds a line there).
  FBX sources and licences in `models/weapons/src/` (not imported: .gdignore), baked by
  `tools/bake_weapons.gd` (`godot --headless --path . -s res://tools/bake_weapons.gd`) into foot.gd's frame (grip at the
  origin, barrel -Z), with `muzzle` / `fore` metas. The packs colour by material, so the tool repaints each material colour
  (`_restyle`: gunmetal and dark polymer) into a 16 px cell of one shared 256 px `colormap.res` and points the UVs at it.
  950-2,800 triangles each: over the ~100 prop guideline, accepted for held guns (one on screen); ballistics are under the same id in weapons.gd `WEAPONS`. One mount on
  the player (team 0, a magazine per gun; reserve ammo is unlimited). Draw/holster, next gun, aim, trigger (its own exact
  rate timer, `_cool`), reload, pad aim assist (`ASSIST_CONE`, `ASSIST_SHARE`), a small muzzle flash, the gun in the hand
  (third person) or in front of the camera (first person). Input is polled; `menu_up` (set by main.gd) and `swallow()` keep
  menu presses out. Guns do not come out indoors, in vehicles or seated. Owned and held guns are `Game.guns`.
  Under the arms the body plays a gun clip (`body()`: "pistol_" set for one-handed guns, "rifle_" for two-handed): idle,
  aim, fire (0.4 s after a shot), walk/run going forward (sideways and back keep the plain walk), reload (sped to
  the gun's reload time; the left arm is the clip's then), and draw/holster: `SHIFTS` picks the stretch of a clip
  where the hand travels and squeezes it into SHIFT_TIME (holstering a pistol plays the draw backwards); the arms
  are the clip's and the gun is hidden for that time. Test: /home/claude/atests/gun_body.gd.
  hero.gd poses the arms for it (`shoulder`, `reach`, a SkeletonModifier3D after the clip). First person with a gun out the
  body is drawn too (player.gd sets `hero.headless`: the Neck bone is shrunk to a point each frame, `_shrink`) and
  `_pose_first` brings his hands to the gun hung by `_view_transform` (models' `view`: pistols close, two-handed guns low
  and right with the stock off the edge; `VIEW_TURN` turns the barrel in so its side shows). Unarmed first person still
  draws no body; player.gd faces the camera's way,
  pulls the camera in and narrows the fov while aiming, and scales look speed by fov.
- `scripts/strays.gd` - `world.strays`: the street machines the guns are for, and the pest-control contract. `STRAYS` (gnat,
  magpie, ox: hp, radius, speeds), `PARTS` (meshes), `SITES` (title, brief, where, leash, groups, pay, unlock by
  `Game.pests_won`), `PRACTICE`. One offer at a time like combat.gd (`offer`, `make_offer`, `accept_offer`, beam, `hint`);
  machines come out within 70 m of the site; the last one down pays (`Game.win_pest`); it lapses overnight.
  Each contract machine shot down counts in `Game.pest_down` (saved), and `_release` leaves that many out, so a reload
  mid-fight does not bring the whole group back. Rounds from the guns on foot (mount `street`) hit only targets marked
  `street` (these), never an air-combat machine. `practice()`
  is the phone's PRACTICE DRONES row. Own RNG, at most 16 live. combat.gd lists `list` as team-1 targets.
- `scripts/stray.gd` - one street machine: harmless (no guns, no body), wanders in ray-tested hops inside a leash round its
  home, darts away when hit (`flinch`), neighbours scatter.
- On-foot combat (1 Dec 2026, branch foot-combat, first pass; supersedes "No ground pursuit yet" above and "Street machines do
  not shoot and the player has no health on foot" below). `scripts/enemies.gd` (`world.enemies`): armed enemies, street
  people as targets, the player as their target, gore, ground pursuit spawns. Every body is a weapons.gd target with
  "tall" (a capsule from the feet: `_strike` finds the nearest along the round, `hit_at` / `hit_dir`) and "flesh" (blood,
  no spark); head shots over HEAD_FROM x HEAD_MULT. Teams: player 0, enemies 1, street people 3 (anyone's rounds hurt
  them). Street people near the player (PEOPLE_RANGE) are listed; hit, they are taken off their crowd (`_seize`: out of
  "street_people"), flee (`panic`, also on any gunshot within PANIC_R) or fall; the dead are remembered by `person_seed`
  for the session (city_crowd.gd `_make` skips them). Crimes: Law PERSON_HIT_HEAT / PERSON_KILL_HEAT, a cop killed Law
  COP_KILL_HEAT, a Clinker Street GANGER_KILL_HEAT. The player takes ENEMY_DAMAGE of a round on foot (Game.hurt, cause
  "shot": the usual reprint, which clears every enemy), CAR_DAMAGE in a ground vehicle. Blood: weapons.gd puffs in dark
  red, cut-out quad decals (DECALS) on what is behind a hit and under it, a pool that spreads under a body; bodies tip
  over (FALL_TIME) and stay BODY_TIME (MAX_BODIES). Bodies: people.gd persons with the hero's rifle_/pistol_ clips
  scaled to them, on a fresh AnimationPlayer of their own (`swap_player`: adding clips to the body scene's shared library,
  or to a copy on a playing AnimationPlayer, crashed Godot 4.5).
  `scripts/enemy.gd`: one enemy (CharacterBody3D): `SIDES` law (slate vest, teal band, LANTERN/WREN/MAUL) and street
  (CLINKER, brown vest, amber band, MOTH/WREN/BELLOWS/MAUL/CINDER); `_pick_spot` scores spots round the player (in sight,
  cover within 1.6 m, flankers off his facing, apart from the others, reachable on the walk grid, scored by path length),
  "move" (follows `_path` corners, re-paths every REPATH s and when stuck) / "fight" with bursts, reaction time, aim error
  by range and his speed, reloads, a flinch and knock-back when hit, the gun dropped on death. At a cover spot he crouches
  and stands to shoot a burst (`_peek`; crouched he is a shorter target, `tall_now`).
  Fixes (fix-combat, 1 Dec 2026): enemies.gd's walk grid (`nav_path`, `nav_covers`): an AStarGrid2D NAV_N x NAV_N of
  NAV_CELL round the player from physics probes (floor near his level, nothing from 0.5 to 1.4 m over it), built over
  NAV_N / NAV_ROWS physics ticks while enemies are up, rebuilt past NAV_MOVE or NAV_AGE; paths string-pulled by rays.
  `scripts/enemy_pose.gd` (SkeletonModifier3D after the clip, on every enemy and on any body that falls): `crouch`
  (hips down, legs folded), `arms` (enemy.gd `_pose_arms`: the gun hung on the line of fire or at LOW_READY from the
  shoulder and the hands IK'd to grip and fore-end, as foot.gd does for the player), `dead` (limp: arms down by the
  sides, one knee out, head lolled) blended in while enemies.gd `_bodies` buckles and topples the node over FALL_TIME.
  `vest`: the torso's triangles (skin weights on the spine bones) pushed out 1.6 cm, skinned to the same skeleton, in a
  64 px cloth with a self-lit band. Blood puffs are clamped to PUFF_NEAR of their camera distance (`puff_size`).
  Hooks: `LOWLIGHT_ENEMY_CROUCH=1`, `LOWLIGHT_ENEMY_DEAD=1`. Test: /home/claude/ctests_fc/rough.gd (headless
  `--fixed-fps 60 -s`: cheat row, grid and paths, cover, vest, bodies lying with arms down, ground pursuit on foot and
  in a car arriving and leaving; ROUGH TEST: OK).
  heat.gd `_ground`: Law or Street 2+ on foot or in a ground vehicle (below PURSUIT_ALT, outdoors) brings up to
  GROUND_SQUAD[level] of that side, topped up every GROUND_GAP s, 26-44 m off behind him; under 1 they leave
  (`clear(side, true)`: only squads heat.gd sent). `enemies.hunting()` keeps the heat from cooling; shooting while
  enemies are up adds no shot heat. foot.gd: `HANDLING` recoil/bloom per gun, spread from the hip and moving
  (`mount.spread_mult`, weapons.gd `_round`), pad aim help (LT snap SNAP_CONE, friction `look_scale` via player.gd
  `look`, magnet), `_marks` (machines + enemies.gd `marks`), hit and kill markers, melee (`melee`: V / pad B, unarmed
  only; a jab posed through hero.poser, PUNCH_DAMAGE). `scripts/foot_hud.gd` (main.gd `foot_hud`): reticle, hit marker,
  ammo panel, health bar, enemy markers, the hurt wedge. CHEATS SPAWN ENEMIES (three ahead, Clinkers and cops by turns).
  Tips gun2, shoot2, firefight, melee. Hooks: `LOWLIGHT_ENEMIES=n` (ahead), `LOWLIGHT_ENEMY_SIDE=law|street`,
  `LOWLIGHT_ENEMY_PASSIVE=1` (stand, do not shoot), `LOWLIGHT_ENEMY_AHEAD=m` (in a row dead ahead). Pictures with time
  in them need `--fixed-fps 60`. Test: /home/claude/ctests_fc/fight.gd (headless `--fixed-fps 60 -s`: an autopilot kills
  three, three cops kill him, a street person shot, a punch; FIGHT TEST: OK). Not done: enemy vehicles, real
  death clips or ragdolls (the limp pose is posed), multi-level paths (the grid is one floor near his level), witnesses
  remembering faces.
- `scripts/bogey.gd` - one hostile machine: `BOGEYS` (stats, guns, difficulty numbers) and `PARTS` (its
  low-poly mesh, built once per kind by `make_mesh`), JET-like kinematics, the state machine (patrol, pursue,
  evade, extend, regroup) and `_avoid_all` (ground and sea with `min_alt`, towers, a ray along the nose, the
  ceiling, the airspace edge).
- `scripts/flight_hud.gd` - the flight display for the outside view, and the host for the cockpit layer. Clean redo
  (3 Dec 2026, branch cockpit): window resolution in the computer's "Exosuit Command Deck" style (dark chamfered
  panels `_module`, `_brackets`, skewed segment `_meter`s, slanted `_tag`s, Chakra Petch / IBM Plex Mono), sized for
  960 tall (`k`); the middle pieces hang off the centre and the corner panels off the edges, so a wider canvas only
  spreads them. Heading tape (5-degree ticks, the nav bug) and heading box at the top; speed block (km/h, a mode tag
  over it, thrust in HOVER / the boost tank in JET) left of centre; altitude block (V/S arrow and m/s, GND radar
  height, red brackets when sinking close to it) right; hull / shield / gun heat / missiles / flares bottom left; the
  control that matters now bottom centre (Game.prompt_key; in the seat view main.gd's help line moves to the top right,
  `_place_help`, and says only how to get the outside view: the 3D panel's screens fill the bottom of the view); the gun cross, nav marker (`_nav_marker`: diamond with
  name and distance, else `_edge_arrow` on an ellipse kept clear of the bottom panels), target brackets, lock
  diamond and tag, lead pipper, red carets on other machines; MISSILE (with the flares control) and LOCKED ON
  banners. `_nav()` is the parcel's drop or the phone's map waypoint; it is handed to cockpit.gd as the static
  `Cockpit.nav` every frame (with `Cockpit.clearance_now`), so the glass and the radar show it too.
- `scripts/cockpit3d.gd` - the aircraft cockpit as a 3D model (30 Nov 2026, like the road cars' cabins; built by car.gd for
  every flyer in place of the old box dash, whose screen texture is still painted and dropped so the world RNG stays in
  step): a suede glareshield with a raised hood and a carbon strip, a wraparound instrument panel (a centre section square
  to the pilot and two side sections swung 15 degrees in, posts at the joints, every face leaning back 20 degrees) with
  three live screens sunk 4 cm into hooded bezels (radar, centre instruments, craft status; their middles about 28
  degrees under the line of sight, 0.6 m out), soft keys, decals from cabin.gd's sheet (switch labels, grilles, warning
  plates), padded sills along the canopy edge, side consoles with buttons, a throttle lever and switches (3 Dec 2026: the side
  screens are 0.25 x 0.14 m, centred 0.17 m along their sections, so both stay inside a 4:3 view; the carbon strip on
  the glareshield lip, which read as a noisy band under the glass, is gone), and a sleek bubble-canopy frame (since
  30 Nov evening; the geodesic frame hid too much): two thin pillars swept back at the edges of the view and one bow
  across the top, nothing across the middle, laid out as curves in the old 320 x 240 screen layout and pushed onto a
  dome round the eye (`_ray`). Uses
  cabin.gd's geometry helpers and textures. Lives in the craft's shell (`car.cockpit3d`); shown only in the cockpit view,
  and while it is the craft's own body meshes (the shell's MeshInstance3D children) are hidden: the centre screen's
  panel switches both. No rain is drawn in the seat view (main.gd, as for the cabins).
- `scripts/cockpit.gd` - the cockpit's flat parts, smooth and at full resolution in the computer's fonts. Since the
  clean redo (3 Dec 2026) nothing is in the old 320 x 240 design space: the glass is laid out in `u` (pixels per unit,
  1 at 960 tall) from the view's middle, each screen in its own viewport pixels. `part` "hud": the green head-up display
  on the glass (flight_hud.gd hosts it 4:3 and centred; `_hud` is a line over a faint halo, `_gt` shadowed text). It is
  conformal: the horizon and pitch rungs (every 10 degrees, numbered, dashed below the horizon), the boresight W, gun
  cross, nav diamond and targets are world directions put through the cockpit camera (`_project`, `_dir`), so they sit
  on what they mark whatever the seat's tilt or the right-stick look. The glareshield's top is about 65 u under the
  middle, so the layout constants (`GLASS_LOW`, `LADDER_*`, `TAPE_*`, `HDG_Y`) keep everything above it: speed (km/h)
  and altitude tapes either side with boxed read-outs, V/S and radar height by the altitude box, the heading scale
  under the canopy bow with the nav bug, mode and boost top left over hull / shield / gun and missiles / flares,
  warnings over the middle, edge chevrons for a nav point or target off the glass (`_ring_point`). `part` "radar" /
  "centre" / "status": one screen each, drawn into a SubViewport on the 3D panel (cockpit3d.gd), redrawn only while the
  pilot looks from the seat. A screen shows at about 0.4 of its pixels, so type is big (24-50 px). Radar: a heading-up
  map scope (`_gather`, built once per world and kept static: land cells and the districts' shapes as one mesh, the
  roads.gd highways, avenue and district streets, building footprints from groundfloor.gd's notes and Kiln's deck
  `buildings`; tops above the craft amber, within 25 m under it bright, the rest dim), range 320 m in HOVER, 700 in
  JET, 1200 with machines about; nav diamond (held on the rim), machines, N on the rim, range / heading / nav distance
  (or contacts) / express clock on the right. Status: the craft from above with its pods (rings rolling, filled
  lifting) and thrust flame, hull / shield / boost / thrust meters, missiles and flares. Centre: the craft's name and
  mode tag, the attitude ball with a bank scale and pointer, km/h, V/S, ALT and GND either side, six labelled
  annunciators (SINK, CEIL, EDGE, LIFT, XPR, MSL) and the status plate with the control that matters now.
- `scripts/vehicles.gd` - the fleet: nineteen recipes, thirteen ground vehicles and six aircraft (shape tables, colours, wheels (`rim`,
  `tread`, `flares`), greenhouse (`roof`, `greenhouse`, `rear_louvres`), handling,
  extra parts, parking spot, `hill` climbable grade and `rough` off-road ability; aircraft also `jet`, `armour`, `weapons`, `muzzle`). Add or change vehicles here, not in car.gd. Speeds (30 Nov 2026, the user found tops underwhelming and wanted more spread; m/s, x3.6 for km/h):
  LANCE 50, VESPER GT 46, STRIX 44, KESTREL 44, BASTION 40, MARSHAL 38, MERIDIAN 34, DUNE RAT 33, RIDGE 30, BRUNT 29, CARRIER 26, PIP 25,
  LOOP 9 21; hover cars in the air 40-54, on their pods 18-30. Each road car has its own `grip` (26 loose to 34 planted)
  and `slide`, so the BASTION, DUNE RAT and the work vehicles step out sooner and the LANCE, PIP and VESPER hold on. All vehicles are
  original designs with invented names; do not copy real cars or use real brand names. The last three (ARCLIGHT,
  HALBERD, SCYTHE, parked along the street west of the ward's centre at z = -2.4) are `facet` craft: car.gd builds
  them hard-edged (`_half_ring(..., facet)`: light chamfers, chined sill, shoulder crease, spine; `_canopy_ring`;
  flat-shaded panels via `_skin_mesh(..., flat)`; twice the stations along the body) with ducted fans for pods
  (`_nacelle`: faceted shroud, lit fan face, seven blades that turn), about 7,000 triangles each. A recipe's `seed`
  gives it its own RNG, so adding one draws nothing from the world's (the other vehicles are untouched: layout dump
  identical). Add another such craft with `"facet": true` and a fresh seed; append it, since `LOWLIGHT_DRIVE` and
  main.gd's `cars[10]` (HALCYON) go by index.
  STRIX (rear-engine coupe: fastback to a low tail, staggered wheels, flat tail wing) and MARSHAL (sport saloon:
  upright three-box glasshouse, shark nose, black box flares, boot lip) were added 1 Dec 2026 as the 17th and 18th
  entries (LOWLIGHT_DRIVE=17 / 18), in the VESPER's family, each with its own `seed` (5201, 5202), parked on the
  street south of the VESPER at (-2, -19.5) and (-2, -26). Layout dump: nothing else moved.
  HARROW (4 Dec 2026, the 19th entry, LOWLIGHT_DRIVE=19, seed 5104): a heavy fan gunship, `facet`, with two lift fans on
  stub wings that never stand up as wheels (`"pods_fixed": true`: car.gd `_pose_pods` keeps them flat, they only tip
  forward with speed; idle spin only with a pilot; no drift marks), deeper ducts (a pod's fifth value, `_nacelle`'s `h`,
  default 0.26), skids and struts as extras, a swept aft wing, and twin tails leaning out (`canted_fins`: [material,
  profile (z, y), half thickness, x, cant, root height], each built on a hinge node at its root; `_prism`'s `parent`).
  The most hull, shield and rockets; slowest to roll. It lives in HANGAR 07 on the Saltflats
  (flats_hangar.gd, below): world.gd `_park_harrow`, right after outlands.build, stands it on the hangar's landing ring
  nose out of the door (with no hangar, `_park_on_pad` puts it on the upper.gd landing pad nearest the penthouse with no
  lift and no courier drop). Layout dump with SKIP_VEHICLES=1: only moving things differ.
  The cockpit status screen draws each craft's own pods from their positions (cockpit.gd), no longer a fixed four.
- `scripts/computer.gd` - the home computer, a cyberdeck console (STATUS with the lease,
  JOBS with three courier contracts, the combat contract and the pest-control contract (five rows), POKER, and HOMES, which hands over to the housing board) drawn with `_draw` and driven by keys forwarded from main.gd. Its palette,
  chamfered panels, brackets and meters follow the user's "Exosuit Command Deck" artifact;
  keep new modules in that style. Fonts are in `fonts/` (Chakra Petch, IBM Plex Mono, OFL).
- `scripts/phone.gd` - the phone (Tab / D-pad up / Back, on foot or in a vehicle, even mid-air; time stops while it is up, so the vehicle waits and its engine idles): a handset drawn with `_draw` in the computer's
  palette that slides up from the bottom-right; home screen of app tiles: GARAGE
  (lists `world.cars`, SUMMON calls `world.summon_vehicle`), MAP, HOMES (opens the housing board), ARMS, TIPS (tips.gd's log),
  SETTINGS (settings.gd's rows, then QUIT TO TITLE through `to_title`) and CHEATS work;
  MESSAGES (`_draw_mail`): Game.social["texts"] newest first, read once selected (tip "messages" while one is unread).
  JOBS (`_draw_jobs`, `_job_use`): three courier offers priced from where he stands (world.gd `phone_offers` /
  `accept_local`, rebuilt after LOCAL_STALE m), then the combat and pest contracts, so work does not need the penthouse
  computer. BANK (`_draw_bank`, `BANK_ROWS`): wallet and bank balances, deposit / withdraw with the fee,
  pay debt from the bank, and STANDING (reputation words per side from `Game.social`, Cast.rep_word). In a vehicle GARAGE's SUMMON says GET OUT FIRST, the housing board's visit (Enter) says PARK FIRST,
  and WARP TO WAYPOINT moves the vehicle with him, stopped; the `phone_ride` tip teaches it. Pauses the game while up; keys are
  forwarded from main.gd. Add new apps to `APPS` and give each a `_draw_` screen.
  The ARMS app lists foot.gd's `GUNS` (buy with `Game.buy_gun`, choose with `Game.hold_gun`) and has the PRACTICE DRONES row;
  CHEATS has ALL GUNS. The handset itself is
  `_draw_shell` (shadow, side keys, brushed titanium frame, bezel, wallpaper) under the app and `_draw_glass_top`
  over it (rounded glass corners masked, camera capsule, home bar, glare); apps draw inside `SCREEN` and keep
  clear of its top 30 units (status bar) and bottom 42 (`_hints` and the home bar).
  The MAP app draws the island top-down (districts, expressway and ramp feet from `roads.routes`, landmarks,
  drops, vehicles, the player) and sets a waypoint (`phone.waypoint_hint`, shown on the HUD), cleared on
  arrival by `_check_arrival` (15 m on foot, 20 m in a vehicle, level distance).
  everything is kept in world metres and drawn through `_to_map` with the window `_view`
  (clipped to the map: `_map_line`, `_clip`, `Geometry2D.intersect_polygons`). The window is the old home window
  while the player and the chosen place are in it; otherwise it widens (eased) to hold both, and the whole of any
  district (`map_bounds`) either stands in. Districts add `map_shapes` (polygons, lines, labels) and `map_marks`
  (destinations: FLATS STRAIGHT, PERIMETER LOOP, KNOT SUMP, EAST QUAY; KILN LOOP, KILN SUMP, KILN NIGHT MARKET,
  KILN EAST QUAY; Kiln's decks add their own). The destination list scrolls with the
  focus. The scale bar switches to 500 m when 100 m is under 24 pixels.
  The CHEATS app is the test kit (`CHEATS` table, `_cheat`): credits, debt, food and energy, deliveries, UNLOCK ALL
  JOBS (every combat tier and pest site), WARP TO WAYPOINT (`_warp`, to the MAP's waypoint, at `_clear_spot`: the
  nearest place round it with a floor and room for him, so never on a drop box; at the controls the vehicle goes too), the saved switches in `Game.cheats` (`ammo` read in
  weapons.gd `fire`, `boost` in flight.gd `_boost`, `armour` in combat.gd `_player_hit` / `_crash`, `needs` in
  game.gd `_process`) and PRACTICE TARGETS (`combat.queue`: machines appear ahead once the player flies above
  `QUEUE_ALT`). Add a cheat: a row in `CHEATS` and a branch in `_cheat`; a switch also needs a `CHEAT_DEFAULTS` entry.
- `scripts/tips.gd` - tutorial tips: a card that slides in (bottom-left on foot, bottom-right in a vehicle) the first
  time the player is in a position to use something, says what it is for and shows its controls as glyphs (keycaps,
  pad buttons, and on a pad a small controller map with the taught buttons lit). `TIPS` is the table (id, tag, title,
  body, `rows` of [[control specs], label], `done` actions, optional `after` and `delay`); `_wanted` lists the
  situations (focus, on foot, driving, airborne, JET, combat, parcel, hunger, phone) most pressing first. A tip is
  learned when one of its `done` controls is used while it is up or after READ_TIME on screen (`Game.tips`, saved;
  `Game.tips_on` switches new ones off). One card at a time, GAP seconds apart. The phone's TIPS app lists them,
  replays a learned one (`replay`), switches tips off and resets them. Made last in main.gd's `_ready` (`main.tips`).
- `scripts/poker.gd` - five-card draw (Jacks or Better) rules and hand scoring.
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
    (`bed_geometry`, `_fridge_shape`), the door's consoles and mood lamp (`_stand`, the use boxes kept and hidden),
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
- `scripts/npc.gd` - street characters. `setup_person` takes a people.gd person with a walk; `setup_pose` with one of
  its POSES (sitting puts the hips on the seat, moving the body a few centimetres at most); `follow(crowd, node)` walks
  crowd.gd's pavement graph, stepping aside (`lat`, STEP_ASIDE) for what crowd.gd `steer` says stands ahead;
  `light_up` gives a smoker a cigarette moved to the right hand each frame. `setup` still builds the old character
  (`models/character.fbx`, Mixamo rig plus the dance, with `models/character_painted.res`), now only the girl in the
  penthouse (`world._spawn_roommate`). A body scene's AnimationPlayer library is shared by everyone wearing that body,
  so clips go in under one name per clip ("walk_<i>", "pose_<clip>"), never a generic name. Ground height is measured
  once per clip instance.
- `scripts/crowd.gd` - (1 Dec 2026; the user: people were "walking all over the street") the ward's street people,
  `world.crowd`, made by world.gd `_spawn_npcs`. A few (WALKERS) walk the pavements: a graph of each block's pavement
  corners (R 9.1 from the block centre) with crossings over the zebras to the next block (CROSSING chance at a corner).
  The rest stay put, by `QUOTA`: sitting on detail.gd's benches (world meta "ward_benches") and on shop-window sills,
  eating or leaning at noodle counters, smoking / on the phone / looking about beside doors, looking in shop windows,
  a pair talking. Spots come from groundfloor.gd's bay record ("gf_ward_bays": doors, counters, sills, `room`) and
  detail.gd's own shop/door spans (`gf_x` / `gf_z`); each must be clear of wall props ("ward_props"), lamp posts
  ("gf_ward_posts"), the ward's terminal, door, stall and drops, and SPACING from other groups. Once the world is complete
  `_tidy` removes anyone within reach of a usable thing (homes' street doors, cigarette machines) or standing in a
  garage's drive-in path (`garage_lanes` / `in_lane`: from the wall face (the portal is recessed into the building since
  detail round 3; only its frame stands garages.gd FRAME_D 0.4 m out) to LANE_DEPTH 7 m past the frame, LANE_SIDE 0.8 m wider each side; `wait_for_garages` waits up to GARAGE_WAIT frames for housing/garages.gd, which comes a few frames late). Walkers go
  round a portal frame their line passes within PORTAL_CLEAR of (`detour`: off the line PORTAL_RAMP before it, PORTAL_CLEAR
  past the frame, then back; with the recessed portals this rarely triggers; from the corner itself when it stands by one): `_round_portals` splits the
  ward's links once the garages are in, city_crowd.gd `_round_portal` each ring side as it is made (Kiln too).
  plates.gd's corner poles (not solid, so no physics test sees them; one at a corner of every crossing, right on the
  walkers' corners): every crowd waits for `plates.done` (`wait_for_plates`, PLATE_WAIT frames), pushes walkers'
  corners POLE_CLEAR (0.55 m) off them toward the block (`off_poles`), adds them to the obstacles `steer` dodges and
  keeps anyone staying put POLE_STAND (0.7 m) away (`near_pole`). A crossing is linked only if its road part is clear
  (`crossing_clear`: knee, waist and head height every 0.5 m between the kerbs; city_crowd.gd `_kerb_off` gives each
  end's pavement): a parked car on the zebra (the ward's LANCE at (-2, 21), boulevard parking bays running into the
  crossing) or a ramp coming down over it (the Crown west ramp at x = -33.5) drops that crossing (ward 46 of 48 kept,
  old city about 235 of 266). Own RNG
  (world.PEOPLE_SEED): nothing else moves. `LOWLIGHT_CROWD_LIST=1` prints who stands where. `bay_spots` (static) turns
  groundfloor.gd bays into spots for city_crowd.gd too; `side_room` tells npc.gd how far a walker may step aside.
- `scripts/city_crowd.gd` - (1 Dec 2026) the old city's street people, `world.city_crowd`: every boulevards.gd `lots`
  block (3 m pavements, boulevard sidewalks, pocket parks, coin car parks). They come out round the camera: a block
  whose centre is within ACTIVE (60 m) gets its people, PER_FRAME a frame, and loses them past RELEASE (85 m); what a
  block gets is fixed by hash(cell) ^ SEED, so it is the same each visit. Per block: 0-2 groups that stay put (STAY;
  seats and stands first: boulevards.gd `people` records park benches, bus-stop bench and waiting spot, car-park pay
  machine; then crowd.gd `bay_spots` over island.gf.bays in that block), each tested against the physics world (a
  ball where the body would be), kept CLEAR_USE from anything usable and out of garages' drive-in paths (crowd.gd
  `garage_lanes`; `_wake` waits for the garages); a walker in half the blocks (WALK_CHANCE)
  going round the block's own pavement ring (`_ring`: the middle between kerb and building line per side; a park's
  wall at PARK_WALL), dodging what `_sample` found solid along the ring, boulevard trees and the people standing there.
  `steer` (4 Dec 2026) takes every ball within reach as one blocked stretch and picks the free offset nearest the
  walker's own (the line itself when free), so a wide box on the pavement is passed round its end; with no free offset it
  falls back to the old one-ball dodge (`_steer_one`). Coastal blocks (road audit round 4) need nothing of their own:
  the waterfront's kerb is a `blvd.maps` entry, which `_kerbs` reads, and the coastal downtown blocks are `core_lots`
  (downtown_crowd.gd). Check: /home/claude/sp_tests (coast.gd: every coastal core block and a sample of the plain ones,
  nobody on the waterfront carriageway, no knee in a solid three samples running; kiln.gd: four Kiln Sump sites, cast
  2.4 m clear).
  At a corner a walker crosses to the facing corner of the next `lots` block one time in three (CROSSING; that block's
  ring is made then, `_link_out`). `LOWLIGHT_CROWD_LIST=1` prints each one made. The rings and `ground_y` read a block's
  kerbs from `_kerbs(cell)` (the block's edge, or a boulevard's or avenue's kerb from blvd.maps; cached) and its lot from
  `blvd.lot_of(cell)`; bays are filed for every `_is_block` cell. The old city outside `lots` and `core_lots` (markets,
  the avenues.gd curves, the Crown deck), Kiln's outer streets and decks have no people yet (Southshore and the Downs:
  south_crowd.gd; downtown's avenue blocks: downtown_crowd.gd; the Saltflats: flats_crowd.gd).
  Hooks a district's crowd overrides: `_is_block`, `_cell_of`, `_pitch`, `_centre`, `_spot_lists`, `_ring` (build it
  with `_ring_from(cell, corners, sides)`), `ground_y`, `_wanted_here`, `_want`, `_link_out`; `stay` sets how many stay
  put per block.
- `scripts/downtown_crowd.gd` - (3 Dec 2026, branch crowd-hud) `world.downtown_crowd`, extends city_crowd.gd for the
  downtown blocks an avenue squeezes (blvd.core_lots, 18 blocks): the parent's rings (the avenue's 4 m sidewalk, the
  side streets' 1.5 m pavements, under the Crown's deck too), stay 1-3 per block. Spots: the avenues' stone benches and
  bus stops (downtown.gd records them in blvd.people), people waiting by each block side's deco lamp standard
  (`_lamp_spots`: downtown.gd's rule for where the lamp stands, read back, never drawn) and the towers' ground-floor bays.
  `_link_out` tests each new crossing along its whole length (CROSS_CLEAR at knee and chest height) and takes out those a
  deck column on the corner stands in (about a third; `crossings_cut`). Own seed per block (hash ^ SEED ^ DT_SALT).
- `scripts/flats_crowd.gd` - (3 Dec 2026, branch crowd-hud) `world.flats_crowd`, extends south_crowd.gd (48 m squares,
  its spot kinds and chains) for the Saltflats: records from flats_props.gd `people` (records only, no numbers drawn):
  "brazier" (the Knot Sump's fires), "front" (every shack's door: lit looked into, dark loitered at), "stand" (scrap
  market stalls and heaps; at the sheds' loading docks a worker on the plinth by an open bay or in the yard before every
  other bay). `_want`: 2-4 groups in a square inside the Knot's circle, elsewhere one in DOCK_ONE_IN squares gets one.
  Walkers: chains along the Sump's open lanes (every fifth column and fourth row of `_sump`'s 7 m grid), cut where a road
  comes within LANE_KEEP of its kerb strip, under a deck lower than LOW_DECK (the flats west ramp's foot), near a highway
  column or outside the Sump; and the kerb strip in front of the scrap market (z = 111.5). No crossings.
  Check (outside the repo): /home/claude/crowdhud_tests/check.gd (headless `--fixed-fps 60 -s`: six downtown and six
  Saltflats sites; feet on the floor, nobody off the pavement unless on a crossing, no knee in a solid; PROBE="x,y,z;..."
  lists the colliders there; CITY=1 adds two boulevard blocks of city_crowd.gd, whose walkers brush a corner rail or
  bollard for a tick or two, as before; CROWD CHECK: OK without CITY). About 15-28 people round a downtown block, 20-31 in the Knot Sump, 1-2 at
  the docks.
- `scripts/kiln_crowd.gd` - (1 Dec 2026) `world.kiln_crowd`, extends city_crowd.gd for the Kiln Sump (finds Kiln among
  `outlands.districts` by its script, `outlands.Kiln`, not by a `ground` member: a district may name anything `ground`) (plan.mid_block
  blocks less the helix blocks and wells; the market block too): same streaming, rings and crossings on Kiln's turned
  grid (ring WALK_LINE outside block_rect, on the 2 m pavements), stay 1-3 per block. Spots from kiln_ground.gd's
  `people` record: two or three round each corner-yard brazier, people hanging about, smoking or on the phone in front
  of shutters and dark doorways (sometimes a pair), looking in at lit shops and menus, and at the night market (block
  MARKET) customers at the stalls and eating at noodle bars and carts (`people["stalls"]`); the market fills up in its
  hours (BUSY 18:00-04:00 on the game clock: 4-7 groups, else 1-2) and its lane joins the walkers' ring at both gates.
  Nobody is out while the camera is above KILN_UP (10 m: on the decks).
  Story sites (story/sites.gd): a site script may hold `var crowd := [{pos, face, clip, seat?}]` (world points, a POSES
  clip; `seat` = seat top for sit_idle): kiln_crowd.gd puts generic people there first when its block wakes. Every
  crowd keeps CLEAR_CAST (2.5 m) from each cast.gd PLACES spot that `world.story.spot(place)` gives, every spot
  cast_sim.gd has resolved (`world.cast.spots`) and wherever each of the seven is now, so the street people never stand
  where a named person stands.
- Every street person is in the group "street_people" with meta `person_seed` (the same person each visit: GAMEPLAY.md's
  generic recruits can be made from it). `world.people_near(p, radius)` lists them: the crowd that witnesses deeds.
- `scripts/people.gd` - the street people (30 Nov 2026): Ink Ribbon's "PSX Rigged Character Bases" (bought by the
  user; ~950 triangles a body), rigged in Mixamo by the user, baked by tools/bake_people.gd into `models/people/`
  (catalogue.tres lists bodies, heads, faces, outfits). `person(rng, sex)` picks a body (m_pants, m_shorts, f_pants,
  f_skirt), one of its outfits (35, 256 px, painted with their own skin), one of 10 head meshes of that sex on a
  BoneAttachment3D at the head bone, and a face (24 male, 26 female, 256 px) among the nearest to the outfit's skin
  tone (read off the hands' UVs), tinted the rest of the way (TINT_RANGE). Walk and stand clips are copies with
  the hips' travel and `speed` scaled to the body (`_clips_for`), and `POSES` (idle_look, idle_chill, phone, smoke, eat,
  rail_lean, sit_idle) are the hero's own clips from models/hero.scn (a pack body), scaled to each body by hips height.
  crowd.gd places them. `person_look(look)` builds one particular person (the cast) with materials of their own.
  `_prime` (5 Dec 2026): the first time a body is assembled, every clip it can play (walk_<i>, stand, pose_<name>)
  goes into its scene's shared AnimationLibrary before anyone wearing it plays; adding one later while others play
  crashed Godot 4.5 (signal 11: the Knot Sump flight crash, once the pack idles and gestures brought many new pose
  names). Never add to that library after a person is out; a person who needs other clips gets enemies.gd `swap_player`.
  Its caches (scenes, textures, meshes, body materials, clips, primed) are static, shared by every People instance
  (seven crowds, the cast, enemies; reset when the world changes), and `_warm` scales and primes every body's clips at
  load (5 Dec 2026: each crowd scaled them again, 50-200 ms hitches; crowd spawning is now 1-2 ms a person).
  Check: /home/claude/ctest/fly2.gd (headless `--fixed-fps 60 -s`, LOWLIGHT_DRIVE=15 LOWLIGHT_ALT=8
  LOWLIGHT_CAM="640,8,40,-90": the HALBERD flies west over the Sump; crashed at x ~560 before) and tour.gd (POINTS).
  The user's Mixamo packs (4 Dec 2026; "prioritize packs"): Male / Female Locomotion, Action Adventure, Gestures Basic
  and loose idles, downloaded on this pack's own body (male_shorts_base), extracted by tools/extract_people_anims.gd from
  anim_src/people/ (git-ignored; sources in D:\Lowlight\Animations Lowlught) into models/anims/people/ (each clip keeps
  its source's `hips`, so `_clips_for` scales by that, not CLIP_HIPS). Walks: WALKS 4 m_walk, 5 f_walk, 6 aa_walk;
  `walk_choices` gives men 4/6 (now and then 0), women 5 (now and then 2); the catwalk (3) is given to nobody. Standing:
  `variant` (npc.gd `setup_pose` calls it) turns a crowd's "idle_look" into a pack idle of the person's sex (IDLES) and
  "idle_chill" into that or a talking gesture (TALK), from a hash of the crowd RNG's state (no draws). Left out: the
  Action Adventure idles (combat-ready, crouched, sneaking) and the angry gesture. Contact sheet:
  /home/claude/peopleanim/sheet.gd (BODY, OUT); count.gd tallies what the street people play.
  `LOWLIGHT_NPCS=off` leaves them out (and the cast).
  Left out of the pack on purpose: the zombie, vampire and white-eyed faces, a face that looked like a well-known
  actor, the textures named after a game character (lara_*, kai_*), underwear and nude skins.
- `scripts/cast.gd` - (1 Dec 2026, GAMEPLAY.md "People and interactions" chunk 1) the named people: `PEOPLE` (NELL, TALLY,
  VEYA, PIKE, GUS FERRO, MIREN, ROAN: name, role, side, home, daily `round` [from hour, to hour, place, activity], likes,
  hates, traits, `links`, favours, `start` bond/trust, fixed `look`), `PLACES`, the bond/trust/rep words, and the helpers
  that build and repair `Game.social` (`fresh`, `repair`: a save without it gets a fresh cast, unknown people are dropped,
  new ones added, values clamped), `where_at(id, hour)`, `audit()`. Static only: no nodes, no RNG. `Game.social` is saved
  under "social" and reset by NEW GAME. Test: /home/claude/ctests/social.gd (headless `-s`, own XDG_DATA_HOME: SOCIAL TEST: OK).
- `scripts/cast_sim.gd` - (chunk 2) `world.cast`, made in world.gd `_ready` after the crowd, set up deferred (it searches
  the built collision). Each of the seven stands at the spot their round names for the hour (`hour()` from `Game.minutes`),
  in the pose of their activity (`POSE`, `POSE_FOR`; people.gd POSES); asleep or on a night run (`HIDDEN`) they are not
  drawn. A story site's `spots` entry (story/sites.gd `spot`) wins outright; otherwise places resolve once into spots on Kiln (`SPOTS`: a local (u, v) hint, a shore line walked in from the sea, or the
  nearest recorded garage's forecourt; `_find` rays for a floor, a capsule for room, off the carriageway, SPACING from
  others at the same place; `_drawn` lifts feet from Kiln's flat collision to the drawn pavement or yard). Someone is
  moved only while the player is NEAR (70 m) from both spots (story and date pins: as soon as neither spot is in the
  camera's view, `_seen`); they do not walk between places yet. Bodies come from
  people.gd `person_look` with materials of their own, lit from the island's pool where they stand. `marks()` feeds the
  phone's MAP (people met at Friend or more: a filled amber dot, hollow while asleep); CHEATS has MEET THE CAST.
  `LOWLIGHT_CAST=off`, `LOWLIGHT_CAST_LIST=1` (where everyone resolved), `LOWLIGHT_CAST_HOUR=h` (pins the hour: pictures).
  Test: /home/claude/ctests/cast.gd (headless `-s`: CAST TEST: OK).
- `scripts/talk.gd` + `scripts/talk_lines.gd` - (1 Dec 2026, GAMEPLAY.md chunk 3 first pass) the talk ring: the use control on
  one of the seven (cast_sim.gd's "Use" body, layer 2, tip "talk"; `cast.talk_to`) opens a ring of TALK, JOB (job givers),
  GIVE (20 cr, a cigarette, the best fish in the cooler (`fishing.give_best`), or a gift carried in `Game.gift_items`:
  likes/hates move bond; cash to Pike/Veya cools their heat a level), ASK (Friend; favours a week: meal, patch-up,
  law/street heat work, the rest are lines), HIRE (stub, greyed below trust 50), DATE (Close: `DATES` sets a meet in
  Game.social["meets"] and a text in ["texts"] (the phone's MESSAGES app); be within DATE_NEAR of them between the hour
  and DATE_LATE after it and `play_date` runs the scene (+bond, dates, state flirting/seeing); missed: -6 and a text;
  cast_sim.gd `date_pins` holds them at the place), THREATEN (-20 bond; nerve 0.5 or under with a "cave" line gives
  something up; the rest refuse: -30 bond and -10 trust in all, Pike adds Law heat 1, Veya Street heat 1; hidden for Pike
  on patrol). Gifts are bought at the odds-and-ends crate by Nell's fish stall (story/market.gd `_gift_crate`, tip
  "gifts") through `open_shop` (`GIFTS`: tag, what, price). The conversation box is sized to its wrapped lines. D-pad or a stick
  flick picks (keys WASD), A / E chooses, B / Esc leaves; main.gd sends it every event raw while `talk.is_open`; time stops
  (Game.paused). Conversations: talk_lines.gd nodes (1-4 lines, 2-3 replies with hidden bond/trust/next/do); the first
  TALK of a day is +2 bond and the next daily node, later ones a short line. Tip "talk_ring" (tips.gd `_wanted`).
  `LOWLIGHT_TALK=<id>[:talk|give|ask|job|threaten]` stands the player before them and opens the ring.
  Portraits (5 Dec 2026; the user: a picture beside the text instead of animated talking): the conversation box draws
  `art/portraits/<face>.png` (`PORTRAITS`, `portrait(id, mood)`, cached) at PORTRAIT 176 px on the left and moves the
  words over; `face` is the cast id for their lines, "you" for the GIVE / ASK menus, "" for the gift crate. A line node's
  optional "mood" tries `<id>_<mood>.png` first. No picture: the box is exactly as before. The user supplies the
  pictures (art/portraits/README.md). Test: /home/claude/ptests/box.gd (draws the box on a backdrop, OUT=png WHO=id
  GIVE=1 MOOD=m; xvfb-run with --rendering-driver opengl3).
- `scripts/act1.gd` - (`world` child "Act1", made in main.gd `_ready`) Act 1, THE CATCH: Game.social["story"]["act1"] steps
  nets -> hide -> tally -> buyers -> car -> done (NEW GAME sets "nets" in `Game.reset_game`; saves without the key are never
  put in it). `node_for(id)` says which talk_lines "story" node TALK opens with, `act(do)` runs a reply's beat (haul, lie_low:
  skips to 18:00 in the squat, broker, heard_*, sell_veya|pike|keel: price less Tally's 10% plus 15 rep with that side).
  cast_sim.gd `pins` keep the needed people in place whatever the hour. HUD line "STORY > ..." (`hud_line`), amber beacons
  over targets, the case prop (gutting table, then by the mattress). story/miren.gd `buy_junk_car` charges JUNK_PRICE and
  calls `car_bought`: the DREGS (PIP's frame, own seed 5301) on the forecourt, appended to world.cars (re-made on load from
  story["junk_car"]); the hatch in bay B (drawn into miren_kit tier PARTS, its own node `parts_car`) is hidden then
  (`show_parts_car`). `LOWLIGHT_ACT1` sets `Game.no_save`: a forced step is never written into the save. `LOWLIGHT_ACT1=<step>` forces a step. Test:
  /home/claude/talktests/act1.gd (headless `--fixed-fps 60 -s`, own XDG_DATA_HOME, BUYER=veya|pike|keel: ACT1 TEST: OK).
- `scripts/story/` - the story's places (sites.gd registry; one script per site, KEEP footprints Kiln's ground leaves empty).
  - `clinker.gd` (+ `clinker_kit.gd` mesh/texture kit, `clinker_garage.gd`) - the CLINKER crew: their two-storey tenement on
    Sump block (2, 0)'s v = 48 face (opening steel door, den with sofas, pool, dice, darts, bonnet bar, gun rack, crates,
    switchable screen; Veya's room upstairs: desk under the Sump map, lamp switch, cot, window) and their chop shop on the
    outer streets (block (-2, -3), off u = -96: lift that lowers, roller door, engine stand, booth, bench `repair_action`,
    stash). Local-frame root node, own lights per interior, `crowd` spots for kiln_crowd.gd. Test: /home/claude/stests_clinker.
- `tools/bake_people.gd` - `godot --headless --path . -s res://tools/bake_people.gd`. Sources in
  `models/people/src/` (.gdignore): `bodies/<id>.fbx` (Mixamo, with skin; BODIES table), `heads/*.fbx` (the pack's
  heads, all in one frame: origin at the neck). Writes bodies/<id>.scn (Skeleton3D with ":" made "_", the body mesh,
  an empty AnimationPlayer; the pack's bald head left out), heads/<id>.res, catalogue.tres. The heads are fitted to
  each body once, from the pack's own head (skinned rest-pose bounds). Faces and outfits are read from
  models/people/faces|outfits; a new outfit is a PNG there and an id in BODIES. It prints FBX texture errors (the
  sources point at the author's own drives); harmless. Lineup pictures: /home/claude/ptest/lineup.gd (N, SEED, POSE).
- `tools/paint_character.gd` - bakes vertex colours and outfit/hair masks (in UV2) onto the
  character from the two reference views in `tools/ref/`, writes `character_painted.res`.
  Rerun it after changing the FBX or the reference images.
- `tools/swap_hero.gd` - builds `models/hero.scn` (the current body, since 30 Nov: the street people's pack, look
  "m_pants,m_guard,m_head8,m_5" via `HERO_LOOK="body,outfit,head,face"`: textured through `tex` metas that hero.gd
  turns into materials, the head on a BoneAttachment3D, each limb's rest turned onto the clips' rig first (`_align`).
  Before that: a Meshy model in a black jacket) from `models/hero_src/hero.fbx` (rigged, Mixamo bone names) and the front picture
  `tools/ref/hero2_front.png`, keeping every clip the old hero.scn had. Raises the skeleton so the soles sit at y = 0
  (Meshy puts the origin at the hips), moves the mesh into rest space, paints vertex colours with `tools/hero_paint.gd`
  (below), retargets each clip by every bone's turn from rest in scene space (both rigs rest in an A pose), scales
  the hips, `speed` and `travel` by hip height, and stores each clip standing on the floor. Reads the clips from
  hero.scn itself, so to rerun it from scratch restore the pre-swap hero.scn from git first. To put on another body:
  replace the FBX and picture, re-mark `JOINTS` (in hero_paint.gd) on the new picture and re-measure its head rules. New clips still go in with import_anims.gd (same
  bone axis convention, Y along the bone).
- `tools/hero_paint.gd` - the hero's paint (29 Nov repaint). The Meshy model has no UVs, one fused shell, wrap-around
  shades and a high collar that the picture lacks, so laying the photo over the head smeared the face. Now the head,
  neck and hands are painted from rules in the hero's own space (metres, standing at the origin facing +Z): skin
  (`SKIN`), hair above a hairline arching from forehead to nape, shades (dark lenses and arms with a teal rim glint),
  ears left skin, lips a shade darker, collar (`_collar`) and shirt (`_shirt`) cut out by position. Clothes are plain
  `CLOTH` colours with grain; on front faces the picture only adds its folds (brightness against `SWATCH`) and teal
  piping. Every colour gets a soft baked light from above and in front. Head measurements come from front and side
  renders of this model; a new body needs them re-measured.
  `tools/paint_hero.gd` repaints models/hero.scn in place with it (mesh, skeleton and clips untouched, ~1 s):
  `godot --headless --path . -s res://tools/paint_hero.gd` (`OUT=res://...` writes elsewhere).
- `tools/bake_hero.gd` - (the body before 29 Nov) built `models/hero.scn` from the rigged source GLB (not in the
  repo): projects `tools/ref/hero_front.png` onto the model as vertex colours and keeps
  an idle pose, walk and run loops and a jump (run and jump are converted from separate
  Mixamo FBX files). The rig is Z-up, so root motion is removed in scene space; each
  clip records its natural ground speed, which `hero.move` uses to keep the feet from sliding.
- `tools/import_anims.gd` - adds Mixamo FBX clips to `models/hero.scn` without the source GLB: drop the
  files in `anim_src/` (git-ignored), `godot --headless --path . --import`, then run it with `-s`. File name
  becomes clip name; bones matched by name (any Mixamo prefix), rotations only (the hero keeps his own
  bone lengths), hips scaled by hip height; loops detected by first/last pose and played in place with a
  `speed` meta, one-shot clips keep their `travel`. Never touches idle/walk/run/jump; `-- --replace`,
  `-- --remove a,b`. Clips downloaded on another Mixamo character come out with arms ~10-15 degrees off
  (different rest pose); download them with the hero loaded in Mixamo.
- `tools/bake_figure.gd` - turns a textured, unrigged model into a vertex-coloured mesh
  (subdivides it, samples the texture, drops the UVs), to be stood in the world with
  `world._place_figure`. Nothing uses it at present (the test robot it made was removed); such a
  figure has no skeleton, so it is a fixed pose.
- `tools/extract_stand.gd` - makes `models/anims/stand.res`, her standing pose.
- `tools/extract_walks.gd` - turns Mixamo walk FBX files into small on-the-spot loops in
  `models/anims/`. The source FBX files are not in the repo.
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
- `shaders/ps1.gdshader` - the surface shader: smooth filtered texture, vertex lighting, the driven vehicle's headlight beam and brake glow (`lamp_px`, see car.gd lamps) (vertex snap and affine UVs only with `retro`), smog (thinner with
  height; lit pixels carry further), optional texture scroll; since 30 Nov per-pixel lights, normals, grain, grime and wet
  (see "The grit pass" below).
- `shaders/sky.gdshader` - the sky: haze, city glow, clouds, lightning, and a far city on the horizon (thickest to the
  east, the penthouse's view). Its `haze` is set from `World.FOG` so distant buildings fade into it. `style` picks the
  night (main.gd `SKY_STYLE`, 30 Nov: 2): 0 the old ringed planet and moon, 1 aurora curtains over the eastern sea,
  2 a nebula round the galaxy's core with shooting stars, 3 the orbital ring arching across the sky (lit stations,
  ships, the planet's shadow); 1-3 share the galaxy band (`galaxy`) and fine starfield (`starfield`). The phone's
  CHEATS row NIGHT SKY cycles them in play (not saved); `LOWLIGHT_SKY=n` for pictures. Sky-only pictures in a few
  seconds: /home/claude/skytests/sky_shot.gd (STYLE, VIEWS="yaw,pitch;...", OUT).
- `shaders/post.gdshader` - rain streaks (off indoors), then 15-bit colour and dithering, all on a chunky
  320x240 grid (`grid`) that does not follow the view's resolution.
  Screen touches set by vfx.gd: `fringe` (red/blue split toward the corners), `flash` (the sky's
  lightning lights the top of the frame; its clock copies sky.gdshader's), `vignette`, `scanlines`.
- `scripts/mainland.gd` - (4 Dec 2026) the far megacity east across the water as geometry (`Mainland`, made after
  the marina): ~3,000 plain towers (1-3 tiers, island facade textures read from `island.defs`, a red beacon over
  150 m) on a land slab in an arc round due east, R_IN 4000 to R_OUT 5700 m from `island.centre`, always outside
  AIRSPACE. ~38,000 triangles in SECTORS meshes, no collision, no lights (own AMBIENT; the smog hides it low down,
  it reads from altitude). Own RNG (SEED); every lot draws its numbers built or not. sky.gdshader's painted
  mainland stays behind it and fades out above 120-320 m (POSITION.y). Cameras' far plane is 7000 (was 1400) and
  the sea grid reaches 7000 for it. `LOWLIGHT_MAINLAND=off`, `LOWLIGHT_MAINLAND_STATS=1`. Its towers use MAX_FACES (4) facade textures, spread through the city's list (each was a draw call per sector;
  the face draws are unchanged, so no number moves).
- `scripts/lod.gd` - (4 Dec 2026) distance detail, run after lighting.gd and before vfx.gd: every static ArrayMesh
  batch wider than MIN_SPAN with no visibility range of its own gets one by its mean triangle area (sampled):
  under FINE and lower than LOW -> NEAR (420 m), under BIG -> MID (950 m), else always drawn (facades, roads,
  roofs, paving: subdivided ~2 m, so their triangles are big). Glowing batches (emission) never go NEAR. Skips
  moving bodies, the Sea and the Mainland. No RNG (layout dump identical). `LOWLIGHT_LOD=off`,
  `LOWLIGHT_LOD_STATS=1` (counts), `=2` (each batch: key, parent, mean area, triangles, height).
  Flight limits: car.gd / bogey.gd CEILING 600, island.gd / plan.gd AIRSPACE 3000; the sea bed's box follows AIRSPACE.
- `scripts/vfx.gd` - every visual effect, one node (`world.vfx`, made last in world.gd's `_ready`), reading the
  finished world and never changing how it is built: wet streets (sets `wet` and the Crown's `dry_mask` on
  road/paving/deck-tile materials, found by texture), neon life (one sign material in 8 flickers, one in 12
  drifts in colour, tower beacons blink), steam (one pooled MultiMesh of smoke wisps from noodle counters,
  street ironwork and rooftop stacks, the nearest 14 vents within 80 m; also car spray, a faint low mist that is gone
  in half a second, and aircraft downwash),
  five holograms (Crown plaza figure, Spire banner, market koi, harbour emblem, ward banner; textures
  `Tex.holo_*`), three searchlights, strobes on the air traffic and tallest towers, thruster glow, and
  the post-pass settings. The puffs themselves (steam, spray, downwash: one MultiMesh ring buffer) are `scripts/vfx_steam.gd`,
  which weapons.gd also uses for smoke. Street steam rises only from ironwork that is drawn: island.gd's and
  detail.gd's `_street_iron` record each grate and manhole (`island.iron`, world meta "ward_iron"), and a hash of
  its position picks one manhole in MANHOLE_ONE_IN and one grate in GRATE_ONE_IN (none under a low ramp or an
  avenue's pavement); never from bare road (30 Nov 2026, the user). A vent with nothing drawn under it (rooftop stacks, Kiln's tenement roofs: `_emitter`'s `stack` height) gets a
  vent pipe and cowl from vfx_steam.gd `build_stacks` (two MultiMeshes). `puff(..., rise, grow)` scales one puff's climb
  and spread; the wisps are `smoke_tex()` (512 atlas of four, FastNoiseLite, cached in user://texcache/smoke/;
  `Tex.puff` still runs for its RNG draws). Engine exhaust (part of "vehicle") is
  `scripts/vfx_jet.gd`: a plume per nozzle in a recipe's `engines` (outer flame in the craft's glow colour, white-hot
  core, flare disc; `shaders/vfx_flame.gdshader`), short in HOVER, growing with speed in JET, long with shock diamonds
  and a violet fringe on boost (the length rides a spring, so lighting the boost overshoots), sputtering when disabled;
  lift fans blow a short plume down while folded flat in the air. Parked craft draw none. `LOWLIGHT_JET=1` (with
  `LOWLIGHT_DRIVE` and `LOWLIGHT_ALT`) starts an aircraft in JET mode, `=boost` holds the boost; /home/claude/htests/
  exhaust_shot.gd frames a craft from behind-quarter (CAR, MODE hover|jet|boost, SIDE, OUT). Tune in its const block; `set_enabled(name, on)` switches one effect;
  `sheltered(p)` says where the deck keeps the rain off. Add an effect: a name in `EFFECTS`, a `_build_`
  function called from `setup`, a branch in `set_enabled`. Add steam vents in `_plan_emitters`.
- `shaders/vfx_*.gdshader` - the effects' shaders, all sharing `vfx_common.gdshaderinc` (ps1's vertex snap and
  smog, a Bayer dither): `vfx_puff` (puffs moved by the shader from their birth time: one of four noise wisps from vfx_steam.gd
  `smoke_tex`, turned and lit top-left, read twice counter-turning so the detail churns, thin parts eroded as it ages,
  smooth alpha, soft edges against the scene's depth (`skip_vertex_transform`: VERTEX is the billboard in view space);
  the instance basis carries size, rise and spread),
  `vfx_glow` (camera-facing lights, blinking per instance, never under 1.6 pixels), `vfx_holo` (additive mask
  with scanlines, sweep and glitch tear), `vfx_beam` (additive cone), `vfx_flame` (engine plumes, see vfx_jet.gd).
- `scripts/story/` - the story's places (sites.gd: KEEP, build, light, spots, map_marks), one script each:
  - `clinic.gd` (+ `clinic_kit.gd`: chamfered boxes, lathes, rods, panels batched per material in the site frame;
    `clinic_tex.gd`: stained tile, floor, cross sign, posters, monitor, tank fluid, Keel keepsakes, cached) - DR. FERRO's
    clinic, a walk-in tenement on Sump block (0, 1)'s north face (local u 13..27, v 56.4..65.4, under SUMP_TOP): street
    door that swings, cross sign; waiting room, surgery, REPRINT room (print tank, chip reader, gurney), Ferro's cot.
    Own inside light list (also pooled, but the stuttering tube). `patch_up(fee)` (the chair; for the health system).
    Spots clinic, clinic_door, ferro_cot, reprint_wake (the player's yaw: main.gd sets rotation.y from it), clinic_hatch,
    clinic_waiting, clinic_gurney, clinic_tank, clinic_inside. Check: /home/claude/stests_clinic/check.gd.
  - `miren.gd` (+ `miren_kit.gd`: batched boxes/chamfered boxes/cylinders/panels in the site frame, two low-poly cars,
    a 512 atlas of posters and boards) - MIREN's garage LOOPSIDE AUTO, Kiln block (2, 2) (local u 112..134, v 106..122,
    forecourt to the Loop): racer on a lift, the junk car for sale (`buy_junk_car()` hook, flavour for now), dyno, tool
    wall, parts cage, coffee corner, race board; her room upstairs (bed nap, record player, helmet). Spots miren_garage,
    miren_room, junk_car, forecourt + miren_bed/sofa/bench/desk/records/counter/smoke.


## The grit pass (30 Nov 2026)
The user: the game "reads as a kids' cyberpunk game"; he wants grounded, adult, low-budget cyberpunk without a big rise
in graphics cost (he plays on a Steam Deck too). Three parts: the palette (textures and colours), the neon clean-up, the
renderer. Their rules are at the top of "Rules for the look". Where an entry below says "...", the Layout entry above still
holds and this adds to it.

### Renderer
- `project.godot` - ... `[shader_globals]` declares the grit pass's globals (gr_quality, gr_detail, gr_lp0..5,
  gr_lc0..5); lighting.gd sets them at run time. A shader that reads a global needs it declared there.
- `scripts/lighting.gd` - `world.lighting` (made in world.gd's `_ready` after `_push_lights`, before the effects): the
  grit pass's plumbing. Reads the built world, changes nothing in how it is built. (1) Per-pixel lights: every frame
  it picks the PIXEL_LIGHTS (6) lights that matter most to the camera (nearest to a point AHEAD 6 m in front of it;
  a light's distance is divided by the square root of its brightness) from a 32 m grid over the island's pool and
  the ward's 96 (inside a bought home: that home's live lights) and writes them to the globals gr_lp* (xyz, w = share)
  and gr_lc* (colour). A light's share eases from 1 to 0 over BAND (4 m of score) before the cut, so lights hand
  over between per-pixel and per-vertex without a pop. (2) Materials: one walk over the 3D view's tree at setup, then
  every MeshInstance3D added later (SceneTree.node_added, handled next frame) whose material is ps1.gdshader gets its
  derived normal map (normals.gd) and strengths by kind (`KIND_*`: ground, wall, small (<256 px) texture, interior:
  normal_strength, detail, gloss). Self-lit materials (emission, the ward's signs) and the island keys in FLAT_PREFIXES (`road_stripe<n>`, the
  road and deck edge stripes) stay flat. Grime is per material:
  on while every mesh drawn with it is scenery (not under a CharacterBody3D, RigidBody3D, Skeleton3D, combat, strays,
  foot, vfx, outside the world, in Housing or `world.indoors`), `grime_floor` = the lowest point of those meshes.
  (Instance uniforms were tried: the city has more instances than the instance-uniform buffer holds.) (3) The detail
  grain: 256 px, value noise + cellular mottle + pores + scratches, painted once into user://texcache/detail/.
  (4) `Game.lighting_high` -> gr_quality. `ground_textures(world)` lists the ground (road, paving, deck tiles,
  fl_yard, kn_yard: `GROUND_KEYS`); vfx.gd's wet list uses it. `LOWLIGHT_GRIT_STATS=1` prints the walk's time,
  materials and normal maps made / read.
- `scripts/normals.gd` - normal maps derived from albedo: brightness is height (Image.bump_map_to_normal_map, BUMP 3),
  mipmapped; memory cache per texture, disk cache user://texcache/normals/<md5 of the pixels>_<VERSION>.png (a
  repainted texture gets a new map; other versions are pruned). Strength is the material's `normal_strength`, not
  baked. Headless makes none. Cold: ~300 maps; warm start reads them (about 0.5 s with the walk).
- `scripts/world.gd` - `mat(tex, uv, tint, emission, alpha_cut)`: `alpha_cut` > 0 makes a cut-out material on
  `SHADER_CUT` (shaders/ps1_cut.gdshader, the same body with PS1_CUT defined: texels with alpha under `alpha_cut` are
  discarded, and alpha no longer marks self-lit pixels, only `emission` does). A separate variant because a discard
  anywhere in a shader costs every material using it early depth testing. A material made by hand for a cut-out sets
  `shader = world.SHADER_CUT` and `alpha_cut`. Normal maps, grain and grime work on cut-outs as on any material.
- `scripts/settings.gd` - ... rows now end with LIGHTING (HIGH / LOW, `Game.lighting_high`).
- `scripts/game.gd` - ... `lighting_high` (saved; saves without it load HIGH). `CHEAT_DEFAULTS` has `perf`.
- `scripts/main.gd` - ... the performance readout (`perf`, top right, CHEATS: PERF READOUT): FPS and 1% low over the
  last PERF_WINDOW 5 s, frame time and CPU process time, draw calls and primitives of the 3D view
  (`view3d.get_render_info`), the LIGHTING setting and the place (`_place_name`: indoors, an outlands district,
  the Heights, the island zone). Updated every PERF_EVERY 0.25 s; frame times kept only while it is on.
  `LOWLIGHT_GRADE=off` switches the colour grade off for comparison pictures.
- `scripts/phone.gd` - ... CHEATS has PERF READOUT (switch `perf`).
- `shaders/ps1.gdshader` - the surface shader (since the grit pass a header over `ps1_body.gdshaderinc`, which
  `ps1_cut.gdshader` shares with PS1_CUT defined for cut-outs): smooth filtered texture, per-vertex lighting from the material's light
  list, smog (thinner with height; lit pixels carry further), optional texture scroll, and the grit pass: on LIGHTING
  HIGH (`gr_quality` 1) the six lights in gr_lp*/gr_lc* are lit per pixel (same wrapped falloff as the vertex light,
  thrown down into a pool under a light overhead (`POOL`), Blinn highlights by `gloss`, much stronger on wet ground and
  sharper in puddles, capped at 0.6) with the normal map (`normal_tex`, `normal_strength`; tangent frame from screen
  derivatives, so meshes need no tangents) and the vertex loop leaves out each one's share (it matches a light by
  position, only for lights in range); the detail grain (`gr_detail` in world space, DETAIL_TILE 0.6 m, `detail`,
  fading out between 8 and 25 m); and on both settings wall grime (`grime`, `grime_floor`: darkening over the first
  1.6 m above the floor with an uneven splash line, and faint vertical streaks; never on self-lit pixels) and wet
  ground (`wet`): darker, puddles from world-space noise that are darker still and flat (no bump), highlights from the
  per-pixel lights in their own colour, and the mirrored-light streaks as before. Roofed ground (`dry_mask` red below
  `dry_below`, green from there to `dry_below2`) keeps SHELTER_DAMP (0.4) of the wetness and no puddles.
  Puddles (3 Dec 2026; the user: the puddle pattern "repeats the same literally everywhere": it was painted into
  the road tile) come only from `puddle_at` (world space: a warped three-octave noise, and a slow `cover` field so some
  stretches stand in water and others are only damp); textures_hd.gd `road` and `wet_road` paint no pools now.
  4 Dec 2026 (the user: puddles still looked the same on every road square): `road` and `wet_road` lost their
  faint damp patches too; `puddle_at` now has dry stretches (`cover` about 40 m: roughly a third of 20 m squares
  bone dry), a `style` field blending broad sheets with clusters of small pools, and potholes (one POT_CELL 7 m
  cell in POT_SHARE 5 holds a round-ish pool kept wholly inside its cell, so no cell edge shows). Ground materials
  (those with `wet`, facing up) blend in a quarter-turned copy of their texture by a world-space field
  (`turn_mix`, about 8 m patches; the normal map follows in its own frame) so the 4 m road and paving tiles no
  longer show the same blotches side by side. One extra albedo sample (and one normal sample on HIGH) on ground.
- Window lights over time (1 Dec 2026, the user): ps1_body.gdshaderinc `window_on` turns each room (5 m of face, one
  2.5 m storey, by world position) of a building face's lit windows on or off for 5-20 minutes at a time (WINDOW_MIN,
  WINDOW_SPAN), WINDOW_OFF (0.3) of them dark at any moment, each switch eased over half a second; an off room's window
  pixels are dark glass. Only on materials with `windows` = 1, which lighting.gd sets on every facade texture but the
  screen wall (`_window_tex`). It can only darken windows the textures paint lit (the mean drops a little).
  `LOWLIGHT_WINDOWS=off` keeps them steady; `LOWLIGHT_WINDOW_SHIFT=seconds` moves their clock (pictures).
- `shaders/post.gdshader` - ... then the colour grade (`grade`, 1 = on): saturation compressed on dull surfaces
  (`grade_sat` 0.72; bright saturated light keeps its own), a toe that lifts the deep shadows (`grade_lift`) paid for
  by slightly lower mids (`grade_pull`) so the mean does not rise, a soft shoulder above 0.8, teal into the shadows and
  sodium warmth into the highlights (`grade_shadow`, `grade_high`). Rain, flash and vignette come after it.
- `scripts/vfx.gd` - ... wet streets: the ground's materials (lighting.gd `ground_textures`) get `wet` and the dry mask:
  one RGBA texture over the Crown and a 500 m square round Kiln Stack, DRY_CELL 2 m a texel: red where a deck roofs
  the ground (the Crown's tiles, exact; Kiln's Midline, sampled from the districts' `sheltered`), green where the
  Skyline roofs the Midline.

### Palette: what each painter is now
- textures_hd.gd
  - `grade(img, sat, val, warm, lit_sat)`: in place; caps opaque saturation keeping lightness, scales value, warms
    (red up, blue down). Self-lit texels untouched unless `lit_sat` < 1. `graded(tex, [sat, val, warm])`.
  - `GRADE`: road, paving, grate, manhole, brick, tenement, neon_frames graded as `cached` stores them.
  - `gritted(tex, profile)`: an old texture graded at its own size, scaled up (wrapped 3 x 3, cubic) to 512, alpha
    re-cut at 0.5 (lit pixels stay where they were), then worn per `GRIT`. Wear RNG seeded from profile and source
    pixels; three shared smooth-noise fields made once a run. Cached as user://texcache/grit_*.
  - `lightbox(variant)`: world.sign_tex (wide shop signs): uneven diffuser with tube bands, an invented alphabet
    (`_alphabet`, strokes on a 3 x 4 grid), a main line plus small script lines, dark steel frame, rain runs, specks,
    grime; 45% are lit faces with dark script. `blade(variant)`: the same for tall blade signs (stalls' vsign).
  - `container(paint)`: a shipping-container side (island/Saltflats/Kiln "box0..3"): rails, corrugations lit left,
    sun-bleached top, rust along the bottom rail and running down, scrapes, dents, a stencilled block of script.
  - `lawn()`, `foliage()`: Skyline beds and tree crowns, dark muted greens, soil and dead patches, lit tops.
  - road and paving: neutral warm-grey bases (no violet). neon_frames: one frame in four keeps a live tube, the rest
    are dead grey sleeves; tenement lit windows tungsten and tube white (no pink or mint).
- facades_hd.gd: `FGRADE` on every face but the screen wall; corporate keeps one strip of its two, dimmer.
- facades.gd: base colours muted (no violet or blue-green walls).
- textures.gd: `shopfront` (the ward's shops, detail.gd) -> `Hd.ward_shop` (1 Dec 2026: lightbox signboard with invented
  script, lit shelves of goods, reflections, steel door, kick plate; detail.gd skips the old grit pass for it),
  `sign` -> `Hd.lightbox`, `vsign` -> `Hd.blade`, `shutter` and `wall` -> `Hd.gritted` (metal, wall);
  `lantern` no longer draws the face-like ink mark (into scratch, so the numbers are drawn as before).
- stalls.gd: every kit material muted and gritted (walls wall, tarps/noren/banners/cloth cloth, crates wood/plastic,
  kiosks/counter/paints paint, ac metal, floor/mats ground, lanterns/shelves lamp, leaf leaf). `stall_paint0` (the
  gate's posts) is a dark oxide red, so the market gate reads as a rusted welded frame, not a red torii.
- island.gd: roof, concrete, metal, rust, crane gritted and muted; "box0..3" are `Hd.container`; new
  "road_stripe<n>" (own RNG, seed 30112026).
- detail.gd (ward): materials muted and gritted; shop glass tungsten/tube; awnings faded.
- roads.gd: barrier-top and edge lines and the bridge towers' strips use "road_stripe<n>"; tower lights white.
- kiln_decks.gd: no violet in the under-deck tint, grey steel, smoky glass (emission 0.03, was 0.12), "kd_teal" is a
  cold white, lawn/foliage, deck-edge line is a stripe; Midline lamps sodium/tube (no pink).
- kiln_deck_build.gd: rooftop slabs and blade signs are "sign<n>" / "stall_vsign<n>" lightboxes, not bare neon.
- kiln_ground.gd: the market's and wells' pink/violet lights are red and amber.
- kiln_sky.gd: `tree` = tapering trunk, two limbs, four hashed clumps (`_clump`, 42 triangles each); ~200 triangles.
- flats_props.gd: chimney bands on painted concrete in oxide red / dirty white.
- groundfloor.gd: the atlases graded (opaque 0.3, lit 0.42); cache stamp includes textures_hd.gd.

### Neon clean-up
Colour and material changes only, plus one width (the accent fins); no random numbers moved. Layout dump vs 93a746b
(prim lines ignored): every changed line is a batch at the origin; vertices 4,873,978 both (origin 4,180,233 both);
batches split by the new keys. Prims differ only by moving things (searchlight beams, 0.01 settles).

- island.gd: new keys, own RNG (seed 30112027): `tube_dead` (grimy grey sleeve, not lit), `tube_white` (dim cold
  fluorescent), `neon_dim<n>` (accent at about a third of the old glow). `_cell_hash(cell)` for choices that must not
  draw. Core towers: one in three (by cell hash) is an accent tower: tier bands and slab roof bands `neon_dim<n>`,
  fins `neon_dim<n>` and narrower (0.16 m; the `_mark` keeps 0.3); the rest: bands `tube_white`, fins `tube_dead`.
  The Spire: tier bands `neon_dim0`, corner strips dead. Harbour Tower's 58 m corner strips dead. Block kerb lines
  `road_stripe<n>` (core 1, mid 2, dock 4). City seawall: top line `road_stripe1`; of the three dots per cell edge the
  middle is a small `lamp`, the others `metal`. Roof-edge neon lines (14% of roofs) `neon_dim<n>`.
- avenues.gd: KERB and the grid kerbs `road_stripe<n>`; the boulevard's median top and crossing line "marking"
  (pale paint); the roundabout island's ring `road_stripe0`, its plinth line `road_stripe1`; the landmark column's
  48 m corner strips `tube_white`, its halos `neon_dim0/1`.
- upper.gd: Crown railing tops `road_stripe1`; plaza podium fascia tubes are warm "lamp" strips; the landing square's
  outlines `road_stripe1/0` (its eight markers stay lit).
- saltflats.gd, kiln.gd: seawall lamp-dots every 9 m kept as boxes, but only one in three (k % 9) is a small sodium
  `lamp`; the rest are dark `metal` fittings.
- kiln_ground.gd: in the Sump, fascia signs, their tubes and lights, and blade signs map the drawn colour onto the
  district accent by a hash of the face point (`_accent`: amber 5, red 4, white 1 in 10; `_accent_key` makes
  "kn_<base><i>_<accent>" from the drawn index's texture). Same numbers drawn. Outer streets unchanged.
- world.gd (ward): `WARD_WALL` tint (warm grey) on the tower materials; signs use `WARD_NEON` (magenta, teal, warm
  white, by the same pick); the discarded Tex.wall colours muted.
- textures_hd.gd neon_frames: the "lit frames round every window" on boulevard buildings were this face: the tile
  repeats every 5 m, so the live frame came back on every other window up a building. Now the live tube is lit only
  along its lintel (glow painted only there) and dead sleeves sit near the wall's tone. (Its own RNG draws a little
  differently: private to the texture.)

Detail pass (2 Dec 2026, city-plan branch): the "magenta pole" and the strong green fin were the accent towers' corner fins
(`neon_dim<n>`, lit from the street up): they are lit from FIN_FROM (18 m) up, a dead sleeve below (marks unchanged). The
screen walls' green wash was their light, a random NEON at 1.6: now `_screen_glow` (the accent 60% toward cold white,
1.1; the Spire's base lights too). Harbour Tower's amber band is `tube_white`, the penthouse rim `neon_dim0`, the Spire's
landing-deck edges `road_stripe2`, dock pier heads a bollard with a small `neon_dim4` light, the market sign towers'
lit cap a steel cap. kiln_deck_build.gd `accent`: Midline (and Skyline lobby) signs, blades and shop tubes show cyan
or cold white by a hash (`kd_<base><tone>_<cyan|white>`, the drawn tone's texture), lights to match. Stall kit shapes:
cart wheels and the gas bottle turned, potted plants a turned pot and leaf lumps, benches slatted with a back.
`stall_goods<n>` (market piles) repainted at 512 (textures_hd.gd `goods`).

Detail round 2 (2 Dec 2026, city-2 branch): the billboards are LED walls (island.gd `_screen`; textures_hd.gd `led_wall`
(variant, state, square): one invented ad over the face in `LED_TONES` (muted amber, steel blue, dull red, grey teal, a
white face, faded magenta), product shapes, headline and small print in invented script, price box, ticker, 64 px
cabinets with seams and uneven gain, dead cabinets and columns, a dark steel frame and catwalk). By a hash of the cell 4 in
10 are lit, 3 half-failed (a dead band, a torn row, dimmer), 3 dark (louvred dead cabinets, two pulled out); keys
`screen_l<v>` / `screen_h<v>` / `screen_d<v>` / `screen_sq0..1` (the Spire's two), framed in `screen_frame`; a lit one throws
its tone nearly white (half-failed at 0.45, dark none). The old "Screen wall" facade is still painted (its draws) but
nothing draws with `screens`. lighting.gd FLAT_PREFIXES has `screen_`. Accent tower fins are lit only over their top
third (`maxf(FIN_FROM, h / 3)`). The Heights' ground (rock, scrub, shore, gravel), hazard stripes and the channel floor
are textures_hd.gd `terrain(kind)` at 512 (textures.gd hands over; avenues' park and the Downs' gravel share them);
`marking`, street_kit's wire and tyre, parked cars' tyres, the Saltflats' and Kiln's amber/steel/bollard/dark/rock and
Kiln's deck amber and stain go through `Hd.gritted`. Remaining neon: upper.gd lift-booth caps and pad markers and the
Heights' pad ring are `tube_white` (lights cold white), the Heights' lookout rail `road_stripe0`, its village canopy edge
`tube_white`, the channel markers `neon_dim4`. Planning (audit2): ward towers capped at world.gd PENCIL (8 x narrow
side); Kiln Sump AC units never run into each other, roof slabs of neighbours lifted by a hash; Midline blade faces stand
proud of their frames. homes.gd `_in_container` keeps a home's door off island.gd `containers` (every dock container
built, AABB; `_discard` trims it).

### Not done yet
- Alpha cut-out trees: ps1.gdshader reads alpha as "self-lit". Needs e.g. `uniform float alpha_cut = 0.0;` (when > 0:
  discard where tex.a < alpha_cut and do not treat alpha as self-lit). Then crowns can be crossed cards.
- Still neon on purpose: the ward's signs (`WARD_NEON`, its accent), kiln.gd / saltflats.gd seawall dots (one in three a
  small sodium lamp since the neon clean-up; the rest dark fittings).

## Rules for the look (do not break these)
- THE PALETTE IS GROUNDED (user, 30 Nov 2026: "reads as a kids' cyberpunk game"). Big surfaces (walls, roads, roofs,
  decks, awnings, containers) are grey, brown, rust and wet black: opaque texels at most HSV saturation 0.25 on big
  surfaces, 0.35 on small painted things, mid-to-dark values, real materials (stained concrete, rust, corrugated
  steel, faded tarp, tile, dirty glass). textures_hd.gd `GRADE` / facades_hd.gd `FGRADE` enforce it per painter.
- Colour comes from light: sodium orange and cold fluorescent white do most of the work. Neon is a small, dense
  accent (signs, a few tubes), never a line along a road or deck edge and never over a big plane. Road and deck edges
  carry a dull reflective stripe (island.gd "road_stripe<n>", not self-lit).
- One accent per district: Kiln Sump amber and red; Midline cyan and white; Skyline warm windows on cool glass,
  white light; Saltflats sodium and hazard yellow; the old city its mix, toned down; the ward magenta and teal, small.
- Everything is worn: dirt at the foot of walls, rain streaks, stains, scuffs to primer and steel, rust bleeding from
  fixings, sun-faded cloth. An old 64 px texture gets this by going through `Hd.gritted(tex, profile)` (profiles in
  textures_hd.gd `GRIT`: wall, paint, metal, cloth, plastic, wood, ground, sign, lamp, leaf).
- Signs are worn lightboxes with dense invented script (`Hd.lightbox`, `Hd.blade`): no real letters or brand-like
  words, no clean glyph tiles, no bare slabs of neon.
- Trees are lumpy crowns of leaf clumps (kiln_sky.gd `tree`), not cones; grass is `Hd.lawn`, not noise.
- Lighting: per-vertex for every light in a material's list, plus per-pixel for the six lights lighting.gd picks
  (LIGHTING HIGH). Still no Godot light nodes; a new light goes in the ward's list or the island pool as before and
  is picked up by both paths. Do not add more per-pixel slots without measuring (each is a light loop iteration in
  every fragment).
- Every ps1.gdshader (and ps1_cut.gdshader) material gets a derived normal map automatically; a material that must stay flat (a sign, a
  screen) is self-lit (alpha 0 or `emission`), or set its `normal_strength` to 0 after lighting.gd has seen it.
- New ground textures: add the island key to lighting.gd `GROUND_KEYS` (vfx.gd's wet list and the ground's normal and
  grain strengths follow).
- LIGHTING LOW is the Steam Deck fallback and must stay the old per-vertex picture: no per-pixel lights, no normal
  maps, no grain (grime, wet and the grade stay: they are cheap).
- The grade must not raise a view's mean brightness; check with `LOWLIGHT_GRADE=off` before and after any change to it.
- THE PICTURE IS CLEAN (user, 29 Nov 2026, after the first playtest: "leaving pixel land", Shenmue as the reference with
  more modern textures). Gone: hard pixels, the vertex snap, texture swim, 15-bit colour and dither, scanlines, the
  320x240 chunky grid. In: linear filtering with mipmaps and anisotropy on every texture, the view at window size with
  4x MSAA, thin rain. The old treatment survives only behind switches nobody sets: `retro` in ps1.gdshader and
  post.gdshader, `VFX_RETRO` in vfx_common.gdshaderinc. Where a rule below speaks of hard pixels, nearest filtering,
  the snap, the swim or the chunky grid, this rule wins. The cockpit was redone in the clean style on 30 Nov, then as a 3D model (cockpit3d.gd). Smooth filtering shows up every low-resolution texture as a blur, so the
  repaint to 512 px matters more now: interiors (housing finishes, furniture), the ward's walls and the stall kit are
  the worst.
- Doors people use are doors.gd: a painted leaf (`Doors.leaf("flat" | "lift", trim)`) on the usable body plus
  `Doors.frame(...)`. Do not stand a textured block in for a door.
- Every 3D surface uses `ps1.gdshader` through `world.mat()`. No StandardMaterial3D. The exceptions are the sky
  (sky.gdshader) and the water (sea.gdshader: the sea and the Heights' reservoir, through sea.gd), which share the smog's
  colour and maths. Water stays near black: deep colour and foam are grey-teal, never blue; its colour is reflected light.
- The target (since 29 Nov) is late PS1 / early PS2: low-poly meshes with real shape, 512x512 textures, hard
  pixels, vertex snap. Everything already built is being upgraded to it. Environment textures are being repainted
  from 64x64 to 512x512 (textures_hd.gd; the painters there went from 256 to 512); plain-colour and character
  textures stay 32x32. Nothing larger than 512x512. Nearest filtering. Every 512 texture has mipmaps; of the
  old 64x64 ones only building faces and roofs do (`Tex._finish_far`): without them a skyline of lit windows
  sparkles and glares. Painting 512 px in GDScript is slow: call textures_hd.gd painters through
  `Hd.cached(name, args)`, which keeps the result in user://texcache/ until the script changes.
- A repainted texture keeps its tile size, its layout and its share of lit pixels, and paints light into the
  surface (lit top-left edges, shadows under sills, stains). One-off features (a grate, a manhole, a patch)
  do not go in a tiling texture: they repeat. Make them pieces and place them (`island._street_iron`,
  `detail._street_iron`) from a hash of the cell, never from a shared RNG.
- Street level is dressed by groundfloor.gd: a new building calls `gf.note` (and a sign on its wall `gf.avoid`) so its
  bottom storey gets a ground floor; do not paint shopfronts into a tiling facade texture.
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
- Props up to ~500 triangles (it was ~100 until 29 Nov): spend them on silhouette and edges (bevels, rounded
  parts, recesses) that read at a distance, not on detail a texture can carry. Merged into batches as before. Characters (the street character and the
  player's body) are the exception: a 95k
  triangle model shown at full detail, with smooth animation, no vertex wobble and a
  brighter base light (set in `world._spawn_npcs`). Coarse LODs and stepped animation
  were tried and looked broken.
- The 3D view is 960x720 (it was 320x240 until the distance read as too coarse). HUD text is drawn at window
  resolution on top. What keeps it old-school at that size is on fixed grids of its own, which do not follow
  the view: the vertex snap (`snap_res`), and the 320x240 chunky grid for rain, colour dither, scanlines
  (post.gdshader `grid`) and the effects' screen-door dither (`vfx_cell`; smoke and steam puffs use stepped blending instead). A new screen-space effect uses
  that grid, not FRAGCOORD. The cockpit is a 3D model with live screens (cockpit3d.gd, cockpit.gd).
- Terrain (terrain.gd) is the one exception to "about every 2 m": it uses a 4 m grid, and its
  materials lower `affine` (0.15 to 0.2) so the larger ground triangles do not swim.
- Ground materials (road, paving, deck tiles) carry `wet` (vfx.gd); a new ground texture should be added to
  vfx.gd's list in `_sort_materials`. Effects added to the frame (holograms, beams, glows) stay faint: they
  must not raise a view's mean brightness (check before/after with `LOWLIGHT_VFX=off`).
- No flashes faster than about 3 a second over large parts of the screen; flicker stays on small signs.
- Raised roads keep grades at 10% or less: car.gd follows the floor's slope and lowers the
  tilted body (`_climb_rate`, `_sag`) but is only tested up to that. Slopes now pull on cars:
  LOOP 9 (the bus) climbs 8.5% at 13.5 of its 14 m/s and stalls from a standstill at about 22 degrees.

## Sound
Music is in (`scripts/music.gd`, a child of main.gd named Music); sound effects are in `scripts/sfx.gd` (child Sfx).
- Tracks are the user's own files in `audio/music/<mood>/` (mp3 or ogg). Adding a file to a mood's folder is all
  it takes; a new folder is a new mood, but it only plays once `mood_for` returns its name.
- Moods, most important first: `combat` (combat.gd or strays.gd `live`), `home` (`world.indoors`), `drive` (in a
  vehicle; aircraft ask for `flight`, which falls back to `drive` via FALLBACK until that folder exists), `menu`
  (phone, computer or housing board up while on the street; indoors and in vehicles the place's music keeps
  playing), `street` (on foot outdoors, silent until a `street` folder exists).
- Several files in a mood shuffle (never the same twice running); one file replays. Mood changes wait SETTLE
  (1.5 s, combat at once) and crossfade (2.5 s, 0.8 s into combat); a mood re-entered within 90 s resumes its
  track where it was. Its own RNG, seeded from the clock: it draws nothing from world generation.
- Level: `Game.audio` master x music (0.8 x 0.5 by default, saved) on the "Music" bus, made in code, set on the
  SETTINGS screens. `Game.music_on` (saved, default on) silences it: `Game.toggle_music` from M or a held pad Back
  (main.gd `back_down`, BACK_HOLD 0.6 s; a shorter press is still the phone). The title screen always asks for `menu`. The tracks sit between -16.4 and -14.2 LUFS as supplied; they are not normalised.
- Test: /home/claude/mtests/menus.gd (LOWLIGHT_TITLE=1) drives the title, the phone's SETTINGS, M and held Back.
  /home/claude/mtests/music.gd prints mood, track, position and fades twice a second (MOVE_AT/BACK_AT
  teleport to the street and back, SEEK_END jumps near each track's end). Headless runs use the dummy audio
  driver, so this proves the logic, not what it sounds like.
Sound effects (sfx.gd):
- Files in `audio/sfx/<group>/` (ogg), Kenney's CC0 packs for now (`audio/sfx/SOURCES.md` says where each came from).
  `SOUNDS`: name -> [group, file stems (`name_*` = _000.._004), dB, pitch wander, bus]; a different file each time.
  `ENGINES`: the loop for the vehicle the player is in (ground, hover, jet), volume and pitch rising with speed;
  `ENGINE_VOICE` gives each ground kind its own pitch and level from the one car file (bike high, bus low).
- It mostly listens, so other scripts need no edits: it polls the screens (phone, computer, title, housing board, tips)
  for open/close sounds, hears menu keys in its own `_input` (it is main's child, so it sees them first), counts the
  player's walked distance for footsteps (concrete outside, wood in the penthouse, carpet in a bought home; a thud on
  hard landings), watches `world.foot` for draw/holster/reload, and hears weapons.gd's `fired` (every weapon, by its
  WEAPONS name), `round_stopped` (on a machine or the world) and `exploded`. Game.message plays a soft blip.
- One-offs from anywhere: `main.sfx.play(name)` (flat) or `main.sfx.play_at(name, position)` (in the 3D view; the
  pool of players lives under world, so it is heard from the view's camera).
- Levels: master x sfx on the "SFX" bus, master x ui on "UI". EFFECTS VOLUME is on the SETTINGS screens.
- Ambience (`AMBIENCE`, `_ambience`): rain and the city hum loop on the "Ambience" bus (master x ambience, RAIN AND CITY
  VOLUME on SETTINGS), mixed by place: open air, under the Crown's deck (`vfx.sheltered`: rain further off), indoors
  (`world.indoors`: rain on the glass, city faint), in a vehicle (both lower, the city fading above 40 m). Mix in `amb_mix`.
- Sources other than Kenney: OpenGameArt CC0 (rain, city hum, car engine). The user's PC keeps the originals in
  `D:\Lowlight\Animations Lowlught\Sounds`; the built-in browser downloads straight into it.
- Car knocks and landings: feel.gd plays "car_bump" (Kenney impact_generic_light), "car_crash" (impact_metal) and
  "car_land" with its shake and rumble.
- Missing: tyres and drift screech, traffic and other cars' engines, thunder for the lightning, room sounds.
- Test: /home/claude/stests/walk.gd (headless, `--fixed-fps 60 -s`) walks, runs, jumps and drives the phone, printing
  `sfx.played`. `LOWLIGHT_SFX_LOG=1` prints every sound with any other hook (LOWLIGHT_GUN, LOWLIGHT_FIGHT,
  LOWLIGHT_DRIVE). Headless uses the dummy audio driver: this proves what plays when, not how it sounds.
Nothing sampled or copied from a game, film or song unless the user supplies it.

## Air combat (how to extend)
- A weapon: an entry in weapons.gd `WEAPONS` of kind gun, missile or decoy; give it to a craft in its recipe's
  `weapons` (or a machine's `guns`). A new kind needs a branch in `fire` and its own flying function.
- A mount on something new (a ground vehicle, the player): `weapons.make_mount(node, muzzle, loadout, team)`,
  then `weapons.fire(mount, name, aim)`; add the node to combat.gd's `_refresh_targets` if it can be hit.
- An enemy: an entry in bogey.gd `BOGEYS` and its `PARTS` (keep under ~150 triangles, glow parts for the neon).
- An encounter: an entry in combat.gd `ENCOUNTERS`; `unlock` is the number of contracts won before it is offered.
- A gun for the hand: an entry in weapons.gd `WEAPONS` (kind gun; `pellets` for a scattergun) and, under the same id, in
  foot.gd `GUNS`, `ORDER` and `SHAPES`. A street machine: strays.gd `STRAYS` and `PARTS`. A pest site: strays.gd `SITES`
  (check it with /home/claude/ftests/strays/sites.gd: solid ground, outdoors, open air).
- Street machines do not shoot and the player has no health on foot. Guns on foot can also hit an air-combat machine in range.
- Today it is opt-in and machines-only: nothing spawns without a contract or the test hook; the world is never in
  `targets`; rounds stop on geometry. The direction has changed (30 Nov 2026, GAMEPLAY.md): violence against people
  is in and gore is allowed; heat and pursuit will spawn enemies without a contract. Civilians and street traffic can
  be hurt (user, 30 Nov 2026). No flashes over large parts of the screen (hit flash is the frame edge only).

## Conventions
- Interactable objects are StaticBody3D with three metas: `prompt` (Callable -> String), `action` (Callable) and
  `tip` (the id of its tips.gd entry; "use" if nothing fits). The player raycast finds them.
- Tutorial tips are part of every control. Adding a button, a control, or a feature that uses one means adding or
  editing its entry in tips.gd `TIPS` in the same change: a new interactable gets a `tip` meta (and a new entry if
  none fits), a new situation (a vehicle mode, a menu) gets an entry and a line in `_wanted`, a changed binding or a
  renamed action is changed in the rows and `done` lists. Name controls only through the specs (`Game.prompt_for`),
  never in the body text. Keep bodies to two lines and five rows at most. Then run `LOWLIGHT_TIPS_TEST=1`: it must
  print "TIPS AUDIT: OK" (every interactable has a known tip, every control resolves on keys and pad, every `done`
  action and `after` exists). A tip that teaches something new to players who learned the old one gets a new id.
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
Hangs (binding): read a tool's top comment before running it (`tools/layout_dump.gd` needs `OUT=<file>` and the scene
path). Give every Godot run its own `timeout` (import, headless test, render: 300 s; layout dump 400 s), one long run
per command. Under `-s` a script error does not quit, it hangs: grep the output for "SCRIPT ERROR|Parse Error|Compile
Error" and stop on a hit; test scripts call `quit()` on every path, and load main.tscn in `_process`, not `_init` (the
autoload is not ready there). Runs over 2 minutes go in the background writing to a file; if the file stops growing for
2 minutes, kill Godot and fix the cause. Renders one at a time (two at once can crash). One retry, then another method.
`LOWLIGHT_SHOT=/tmp/out.png LOWLIGHT_CAM="x,y,z,yaw" godot --path . --rendering-driver opengl3`
saves a frame after 60 frames (`LOWLIGHT_FRAMES=n` to change that) and quits. `LOWLIGHT_RES="320,240"` sets the 3D
view's size and `LOWLIGHT_BOX_NEAR="x,z,r[,x,z,r...]"` prints every island `_box` drawn within r of each point (what a picture
shows); `LOWLIGHT_BOX_NEAR=1` prints the big flat self-lit ones. `LOWLIGHT_TEX=64` brings back the old 64x64 textures (`LOWLIGHT_TEX=256` paints the repainted ones at 256) (and removes the street ironwork), for before/after pictures.
Steam Deck build: the committed export preset "Steam Deck" (export_presets.cfg: Linux x86_64, custom feature `deck`, pck
embedded, writes `build/LOWLIGHT.x86_64`; `build/` is git-ignored but for its .gdignore). In the editor: Project > Export >
Steam Deck > Export Project (needs the 4.5 export templates installed). Headless:
`godot --headless --path . --export-release "Steam Deck"`. `addons/build_id` (an editor plugin, enabled in project.godot)
puts the HEAD commit id into every export as res://BUILD_ID, so the HUD shows it; it reads loose refs and packed-refs.
Test an export: run the file from a folder with no .git, `--headless --quit-after 300`, then a LOWLIGHT_SHOT under xvfb with
`--resolution 1280x800` (the build id bottom-left must be HEAD's). `main.gd deck()`; `LOWLIGHT_DECK=1` tries it in the editor, run with
`--resolution 1280x800`. Full screen at 1280x800, canvas 1536x960 (keep height), 3D view 1280x800 with 2x MSAA (4 Dec 2026; 4x elsewhere) on the Mobile renderer (project.godot `rendering_method.deck="mobile"`: no Godot light nodes are used, so Forward+ buys nothing; pictures matched within about one level in 255), post grid 320x200, ps1.gdshader
widens `snap_res` to match; the computer, housing board and cockpit stay 1280-wide (4:3) and centred. The PC build is unchanged.
`tools/layout_dump.gd` lists every mesh in the world; run it before and after touching generation to prove nothing moved. `LOWLIGHT_PC=1` opens the computer, `LOWLIGHT_PC=jobs` / `poker` open those modules and
`LOWLIGHT_PAD=1` shows pad prompts and help line from the start,
`LOWLIGHT_PHONE=1` pulls up the phone (`LOWLIGHT_PHONE=garage` / `map` / `arms` / `tips` / `cheats` opens that app),
`LOWLIGHT_DRIVE=n` starts in vehicle n (add `LOWLIGHT_ALT=30` to start the hover car in the air,
`LOWLIGHT_VIEW=chase` for its outside view, `LOWLIGHT_JOB=1` to start with a contract; on foot, `LOWLIGHT_VIEW=first` gives first person and `LOWLIGHT_LOOK="x,z"` faces a point). `LOWLIGHT_FREE=degrees` holds free look turned that far. `LOWLIGHT_EYE="x,y,z"` with `LOWLIGHT_AT="x,y,z"` (and `LOWLIGHT_FOV`) takes the picture from a free camera, tips off; `LOWLIGHT_PITCH=degrees` tilts the player's view. `LOWLIGHT_TURN=degrees` turns the player's body
(0 faces the camera) and `LOWLIGHT_CLIP="walk,0.3"` freezes it at one moment of a clip. Camera yaw + 90 is the compass heading; the Spire is at about (126, 126) and the penthouse floor at (209, 60, 98).
Scripted tests that deliver parcels or pay the lease write the save file; delete it afterwards.
A ground vehicle that ends up in the sea is put back on its last safe road after 1.5 s
(`island._rescue_vehicle`). Run headless driving tests with `--fixed-fps 60` so each frame is one physics tick.
`LOWLIGHT_FIGHT=drones|interceptors|gunship|n` starts in JET mode in the air (HALCYON over the sea east of
the city, or the aircraft LOWLIGHT_DRIVE picks) with that encounter, or a mixed swarm of n, ahead. Scripted
tests and render scripts for air combat are in /home/claude/atests (pilot.gd autopilot, survive.gd, contract.gd).
Guns on foot: `LOWLIGHT_GUN=<id>` (any id in foot.gd ORDER) gives that gun in memory and starts with it drawn
(needs an outdoor `LOWLIGHT_CAM`), `LOWLIGHT_AIM=1` holds aim, `LOWLIGHT_FIRE=1` holds the trigger, `LOWLIGHT_SIDE=degrees`
swings the third-person camera round the player (90 from his right, 180 from the front). `LOWLIGHT_STRAYS=practice` puts the
practice machines in front of the player, `LOWLIGHT_STRAYS=<site index>` accepts that pest site and puts its machines out;
`LOWLIGHT_PHONE=arms` opens the ARMS app. Tests: /home/claude/ftests/hand, /strays and /merged (loop.gd: the real gun
against the real machines). Give each run its own `XDG_DATA_HOME` so the save file is not shared.
`LOWLIGHT_VFX=off` builds no effects (vfx.gd), for before/after pictures; `LOWLIGHT_VFX="steam,holo"` leaves
out the named ones (wet, neon, steam, holo, search, strobe, vehicle, screen).
The Crown's deck is at y = 12 (`LOWLIGHT_CAM="112,12.1,126,0"` stands on it beside the Spire; `LOWLIGHT_ALT=12.3`
puts a ground car on it). Its ramps: "crown north ramp" from the street at (112, -75) up x = 112 to the deck at
(112, 77), and "crown west ramp" from (-47, 168) along z = 168 to (105, 168). Ground lifts stand at (116.6, 162.1),
(191.4, 145.9) and (88.6, 117.9); the feature plaza is the block at (126, 154).
Road audit (2 Dec 2026; tests outside the repo in /home/claude/roadtests): probe.gd (headless `-s`, OUT=json, ONLY=key
prefixes) walks every streets.gd line and roads.gd lane in 1 m steps (floor ray, lane box 0.4-1.55 m over the floor,
headroom, past each route end); analyze.py <json> <prefix> writes a clustered issue list and a top-down map; cityobs.py
lists solids by how far they reach into a city carriageway; drive.gd (`LOWLIGHT_DRIVE=2 TRIPS=idle,idle,deckloop,
causeway,crownn,crownw,helix,under`, `--fixed-fps 60`) is an autopilot (the first two trips of a run never move: start
with two `idle`); ldump.gd is layout_dump.gd with node paths named by script and mesh centres (boats, marina craft and
the roommate differ every run). Rules it enforces: nothing solid past a city block's kerb (10.1 m from its centre:
dock containers, tackle kiosks, shop kiosks go on the pavement or are left out), no column in a crossing, no open
space under a ramp foot. Findings and what is still open: /home/claude/out/roads/findings.md.
Round 2 tools (same place): crest.gd (roads only, see roads.gd), drive.gd trips joinN15|joinN40|joinS15|joinS40 (the
arterial stub / east bridge join at speed, flying start; JOIN_ACROSS lane), JOLT_TRACE=<m/s2> prints every tick over
that with the floor under each wheel; traffic is removed unless KEEP_TRAFFIC. /home/claude/roadtests2/seams.gd
(Southshore ground boxes and floor steps round AT="x,z"). Pictures: /home/claude/out/roads2.
Round 3 tools (/home/claude/roadtests3): crest.gd (crest.gd plus ALL=1: every failing sample), foot.gd (roads only: the
highest deck point on land at each slip-road foot), drive3.gd (drive.gd plus trips wf<J>+ / wf<J>- (through each foot
junction along the waterfront, both lanes), on<J> / off<J> (waterfront onto the ramp, down the ramp onto the
waterfront; ON_SIDE=-1 the other way), J = N H S W; JCHECK=1 first scans both waterfront lanes and the middle through
each junction for floor steps and solids), shots.env (SHOTS for roadtests/shots.gd: each junction's driver's eye and a
high oblique). Pictures: /home/claude/out/roads3.
Round 4 tools (/home/claude/roadtests4): wfall.gd (every coastal edge of the old city: clear width from the seawall line
by rays at 0.5 and 1.2 m, what stops them, and the usable market counters), probe.gd (PART=feet,walk,gantry: each slip
road's lanes across the seawall line every 0.1 m (worst floor step), Southshore's boardwalk floor against its drawn
0.3 m, every gantry's nearest lamp and other deck), drive4.gd (drive3.gd plus trips chainH+/- (south from the harbour
junction round the coast to x = 224) and chainS+/- (east from the south junction, north to Spire Avenue's T, east
along z = 168)), suite.sh, shots.env. Pictures: /home/claude/out/roads4 (before/, after/, pair_*.png).
The avenues (avenues.gd): the boulevard runs from (-56, -78) by (20, -100), (92, -100), (136, -82) and (157, -38)
into the roundabout at (182, 14) (island radius 14, ring to 26); crescent round (14, 140) at radius 24 with the park
inside; plaza octagon round (-112, 56). `LOWLIGHT_CAM="60,1.7,-99,0" LOWLIGHT_LOOK="120,-96"` looks down the boulevard.
The Heights: summit pad (-584, 90, -184); switchback foot (first turn) (-358, 5, -315), legs at x = -380
to -584 every 34 m between z = -315 and -200; causeway joins the ring's west side near (-258, 14, -22),
lands at (-312, 5, -138); dam crest x = -600, z -160..-66 at 37 m; channel from (-580, 26.5, -112) to
the apron (-313, 1.5, -103); village and terminal round (-318, 5, -240); radio mast (-462, 58, -62).
Housing: `LOWLIGHT_HOME=<listing id>` starts inside that home (ids in listings.gd: capsule, unit4c, studio, onebed,
family, loft, dock, corp, duplex, highrise, skyhold, den, vat, squat, hostel, houseboat, villa, mansion, sumproom,
midflat, skyglass, shedloft, workshop, spireapex, tidecrown, kilncrown; add
`LOWLIGHT_DECOR=1` to buy it and place a few pieces), `LOWLIGHT_BOARD=1` opens the listings board, `LOWLIGHT_CAT=1`
buys the fifth listing and opens decorate mode, `LOWLIGHT_HOUSING_TEST=1` runs `homes._self_test`. The self-test
buys, places and saves, and wipes the save file (`_wipe_save`): never run it against a save worth keeping.
`LOWLIGHT_DRIFT=1` (with `LOWLIGHT_SHOT`) drives a scripted handbrake turn for a picture (in the hover car it holds
the hover drift; `LOWLIGHT_DRIFT=2.7` takes the picture at 2.7 s instead of 2.1). Hover drift trace test:
/home/claude/fltests/hover.gd (`HOVER_DRIFT=1`, `ACC=frames` of throttle first).
`LOWLIGHT_SMOKE=1` starts with a lit cigarette. Gesture and smoking tests: /home/claude/atests/cigs_test.gd
(headless, writes and reloads the save: delete it after), bed_shot.gd and machine_shot.gd (pictures, xvfb).
Tips: `LOWLIGHT_TIP=<id>` holds that card on screen for a picture (`LOWLIGHT_TIP_DONE=1` shows it learned; with
`LOWLIGHT_PAD=1` it shows pad glyphs and the controller map), `LOWLIGHT_PHONE=tips` opens the TIPS app,
`LOWLIGHT_TIPS_TEST=1` runs the audit and quits. The scripted tip test is /home/claude/tests/tips_test.gd (run
headless with `--fixed-fps 60 -s`); it deletes the save file.
The highways: ring north side `LOWLIGHT_DRIVE=1 LOWLIGHT_ALT=14.5 LOWLIGHT_CAM="-40,15,-236.5,90"`; east
bridge eastbound `LOWLIGHT_CAM="430,15,8.5,96"` (same DRIVE/ALT); the Knot's centre about (590, 75):
spur deck `LOWLIGHT_CAM="597,27.3,40,180"` on foot, bridge deck under the spur (590, 18.2, 66), the
loop's run under both (590, 8.5, 82). Ramp feet: the four plan.gd PORTALS. Tests outside the repo:
/home/claude/hwtests/check.gd (plans roads.gd alone, headless `-s`: grade, crest launch speed, headroom
between every pair of decks over each other, portal feet, splice points; prints CHECK OK),
drive.gd (headless `--fixed-fps 60 -s`, PATH_TRIP=ring|arterial|knot|loop|west: an autopilot drives car 1
along routes and fails if it drops under a deck or leaves the floor), eye.sh / eye.gd (a picture from
any eye point: EYE="x,y,z" AT="x,y,z"; the top-down overview is EYE="560,420,150" AT="560,0,60"),
map.gd + look.py (top-down PNG of decks over the land, edge-to-land distances).
The Saltflats: loop corners centred on (856, ±176) and (584, ±176) at radius 130 (the SE apex is about (948, 268));
`LOWLIGHT_CAM="981,1.5,150,0" LOWLIGHT_LOOK="955,250"` is a driver's eye into the SE corner,
`LOWLIGHT_CAM="725,1.5,-280,0" LOWLIGHT_LOOK="725,100"` looks down the Flats Straight; the Knot Sump lanes run along
x = 555 and z = 42 (`LOWLIGHT_CAM="555,1.7,62,0" LOWLIGHT_LOOK="556,-20"`); tank farm round (900, -220); cranes at
x 999-1015, z -160, -75, 100, 175; drops at (1007, 34) and (591, 96), terminal (729, -60). A free camera for pictures
(no player body in the frame): /home/claude/fltests2/shot.gd (EYE, AT, OUT). Headless checks:
/home/claude/fltests2/land.gd (`--fixed-fps 60 -s`: land grid, lane obstacle rays, summons, a 1.3 km lap of the
loop).
The Saltflats, how to add to it: a road is an entry in `GRID_ROADS` or `PORTAL_STREETS` (the ground, kerbs, markings, lamps and
junction fillets follow from the field); a use is a rectangle in flats_props.gd `ZONES` and a branch in `build`;
a one-off structure gets its own RNG from `_own(position)` and a footprint test with `_ok`.
Kiln Stack (piece 2): Kiln centre (140, 0, -560); a driver's eye on the loop `EYE="304.6,1.4,-659" AT="372.7,1,-570.6"`;
down a Sump street (v = 48) `EYE="40.5,1.7,-545" AT="144.8,1.6,-510.1"` (EYE/AT: kgtests/eye.sh); the night market's lane
from its west gate `EYE="84.1,1.7,-552.9" AT="127.8,1.8,-538.7"`; an outer street (v = 96, east)
`EYE="306.5,1.7,-409.2" AT="253,2,-422.3"`; a high oblique `EYE="330,110,-360" AT="130,0,-570"`; the portal
(391.46, 0, -427.82). Tests outside the repo: /home/claude/kgtests/land.gd (`--fixed-fps 60 -s`: land grid, deck
columns stood at plan.kiln_columns() and lane rays at 0.6 m along every lane, no vertex over 12.5 m under the
Midline's footprint, seven summons, a 1.4 km lap of the loop), kgtests/eye.sh (pictures), kgtests/where.gd
(UV="u,v,y;..." prints world points).
Kiln's highways (eye.gd EYE/AT): North bridge deck (eye.gd): EYE="2,17.5,-272" AT="88,13.5,-405". Kiln link bridge: EYE="527,13.6,-353" AT="445,12.5,-455". Causeway under the link: EYE="540,3.5,-424" AT="470,8,-412". Saltflats north bridgehead: EYE="603,1.7,-296" AT="590,1,-380". High oblique of all three: EYE="300,420,-60" AT="300,0,-400" FOV=75.
Kiln's highway tests: /home/claude/khwtests (check.gd also checks plan.KILN_PORTALS; drive.gd PATH_TRIP=north|kilnlink|causeway).
Kiln's decks: - Midline main street (v = 0) looking west from the east end: EYE (315.0, 15.6, -500.0) (local (185, 3)), AT local (60, 3). - Skyline boulevard (loop, v = 48 side): EYE local (-85, 31.6, 45.5), AT local (40, 34, 45.5). - Light well (-2, 1) from its north street: EYE local (-72, 18, 97), AT local (-72, 2, 68). - Under the Midline on the Sump street u = -48: EYE local (-45, 1.7, 110), AT local (-45, 8, -20). - High oblique of the stack: EYE local (260, 130, 320), AT local (0, 20, 0). - Sump helix west's top mouth onto v = 0: EYE local (-172, 18, -6), AT local (-178.5, 8, 22). - West garden and its fountain: EYE local (-30, 32.4, 55), AT local (-24, 31, 24). - On foot: `LOWLIGHT_CAM` with the world point of local (0, 14.1, 96) stands on a Midline street; (0, 30.1, 0) on the Skyline's central crossing. A car on the decks: `LOWLIGHT_ALT=14.3` / `30.3` with a CAM over a deck street. - Inside a helix: /home/claude/kdtests/eye_route.sh OUT "kiln sky helix east" S ACROSS (a driver's eye from lane_pose).
Kiln's deck tests: /home/claude/kdtests/decks.gd (DECKS OK), drive.gd (TRIP=helix|north); /home/claude/p2tests/deckdrive.gd adds TRIP=bridge|link (the north bridge and the kiln link driven onto the Midline) and p2tests/streets.gd (headroom over every district street, Kiln's in world coordinates).
Kiln, how to add: a street is a line in `_plan_roads` (kerbs, markings, lamps and junction fillets follow from the field);
a Sump block type is a branch in kiln_ground.gd `build`; an outer use is a kind in `_outer`; a one-off structure gets
its RNG from `_own(position)` and a footprint test with `_ok`. Decks: - A deck block: plan.gd's MID_R / SKY_R decide; a light well: plan.KILN_WELLS. The railings, slabs and streets follow. - A Midline building type: a branch in kiln_deck_build.gd `build` (record its footprint in `d.buildings`). - A Skyline garden instead of a tower: add the block to kiln_sky.gd GARDENS. - A lift: an entry in kiln_decks.gd LIFTS (low and high local points with facings). - A helix: an entry in kiln_routes.gd HELICES (block, frame, levels, quarters); kiln_decks.gd finds its mouths and kiln_deck_helix.gd builds its core and posts. Run check.gd for the gaps between turns and the grade.

## Performance (4 Dec 2026)
Per-frame savings that change nothing on screen near the player: car.gd rests a ground vehicle nobody drives once it
has sat still on the floor for REST_TICKS (its physics tick is skipped until it is driven, given `vel` or moved; a
summon or warp moves it, so it settles again); boat_drive.gd ticks a boat tied up at its berth more than FAR_TICK from
the camera every FAR_STEP ticks (scaled delta) and skips its relight and spray there (relit once first); boats.gd relights
a boat only within RELIGHT_RANGE of the eye (once always). Measured headless at Crown Avenue, per frame: parked cars
0.63 -> 0.31 ms, moored boats 0.54 -> 0.05, scenery boats 0.45 -> 0.13. Biggest left: traffic.gd (~1.2-1.4 ms; drawing
far vehicles on alternate frames was tried and saved nothing downtown). Profilers outside the repo: /home/claude/perf
(prof2.gd times each script's per-frame work directly; rest.gd: parked cars rest, a summon wakes and settles one, it drives).

