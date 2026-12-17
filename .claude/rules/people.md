---
paths:
  - "scripts/npc.gd"
  - "scripts/crowd.gd"
  - "scripts/city_crowd.gd"
  - "scripts/downtown_crowd.gd"
  - "scripts/flats_crowd.gd"
  - "scripts/kiln_crowd.gd"
  - "scripts/south_crowd.gd"
  - "scripts/people.gd"
  - "tools/bake_people.gd"
  - "tools/extract_people_anims.gd"
---
# Street people and the crowds

Moved from CLAUDE.md on 16 Dec 2026 (word for word, then corrected that day where it contradicted the code).
Claude Code loads this file when Claude reads or edits a file under `paths` above; the index in CLAUDE.md says
what is where.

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

- `tools/bake_people.gd` - `godot --headless --path . -s res://tools/bake_people.gd`. Sources in
  `models/people/src/` (.gdignore): `bodies/<id>.fbx` (Mixamo, with skin; BODIES table), `heads/*.fbx` (the pack's
  heads, all in one frame: origin at the neck). Writes bodies/<id>.scn (Skeleton3D with ":" made "_", the body mesh,
  an empty AnimationPlayer; the pack's bald head left out), heads/<id>.res, catalogue.tres. The heads are fitted to
  each body once, from the pack's own head (skinned rest-pose bounds). Faces and outfits are read from
  models/people/faces|outfits; a new outfit is a PNG there and an id in BODIES. It prints FBX texture errors (the
  sources point at the author's own drives); harmless. Lineup pictures: /home/claude/ptest/lineup.gd (N, SEED, POSE).
