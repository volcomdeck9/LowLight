---
paths:
  - "scripts/boats.gd"
  - "scripts/boat_kit.gd"
  - "scripts/boat_tex.gd"
  - "scripts/boat_drive.gd"
  - "scripts/marina.gd"
  - "tools/boatroom.gd"
---
# Boats and the marinas

Moved from CLAUDE.md on 16 Dec 2026 (word for word, then corrected that day where it contradicted the code).
Claude Code loads this file when Claude reads or edits a file under `paths` above; the index in CLAUDE.md says
what is where.

- `scripts/boats.gd` - `world.boats` (30 Nov 2026, built on a branch, now in main; the user asked for "a few futuristic boats"): four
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

## Drawn between ticks (17 Dec 2026)
boats.gd's boats (moved in `_physics_process`) opt into physics interpolation (`_make`) and are reset once when first
placed; boat_drive.gd's boats opt in too (`_init`, `_boat_tick`, a jump of over 1 m between ticks drawn at once).
