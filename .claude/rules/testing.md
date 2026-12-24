---
paths:
  - "tools/layout_dump.gd"
  - "scripts/main.gd"
  - "export_presets.cfg"
  - "addons/build_id/**"
---
# Testing without a screen: hooks, places, tools

Moved from CLAUDE.md on 16 Dec 2026 (word for word, then corrected that day where it contradicted the code).
Claude Code loads this file when Claude reads or edits a file under `paths` above; the index in CLAUDE.md says
what is where.

In the repo since 23 Dec 2026 (the /home/claude/... folders named below were scratch space and are gone in a new
session: keep new tests in `tools/tests/`). Headless, each with its own `XDG_DATA_HOME` (they write and reset the save):
`XDG_DATA_HOME=/tmp/x godot --headless --path . --fixed-fps 60 -s tools/tests/<name>.gd`
- `rules.gd`: saves (parcel, damaged file), messages, gift and favour answers, pad help, passing out, eviction ("LOGIC DONE bad=0").
- `act1.gd`: THE CATCH played through its conversations for each buyer, the title without a save ("LOGIC2 DONE bad=0").
- `sweep.gd`: every phone app, vehicle, home and delivery point, the cast's ring, heat and a reprint; grep it for SCRIPT ERROR.
- `shots.gd` (xvfb, `--rendering-driver opengl3`, no `--headless`): many pictures from one boot. SHOTS=<file of
  `name|ex,ey,ez|ax,ay,az|fov` lines> OUT=<folder> HOLD=<frames each, 6 is enough>. Run nothing else beside it (memory).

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
`--resolution 1280x800`. Full screen at 1280x800, canvas 1536x960 (keep height), 3D view 1280x800 with 2x MSAA (4 Dec 2026; 4x elsewhere) on the Mobile renderer (project.godot `rendering_method.deck="mobile"`: no Godot light nodes are used, so Forward+ buys nothing; pictures matched within about one level in 255), post grid 320x200 (it only spaces the
rain now; ps1.gdshader widens `snap_res` to match, which matters only under `retro`); the computer, housing board and cockpit stay 1280-wide (4:3) and centred. The PC build is unchanged.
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
