---
paths:
  - "scripts/traffic.gd"
  - "scripts/traffic_mesh.gd"
  - "scripts/fleet_kit.gd"
  - "scripts/fleet_parked.gd"
---
# Scenery traffic and parked cars

Moved from CLAUDE.md on 16 Dec 2026 (word for word, then corrected that day where it contradicted the code).
Claude Code loads this file when Claude reads or edits a file under `paths` above; the index in CLAUDE.md says
what is where.

- `scripts/traffic.gd` - scenery traffic on raised roads (rewritten 4 Dec 2026, the junctions; the user: cars "just
  disappear and reappear" and the joins made no sense for the way cars moved). ONE network (`world.Traffic`) over the
  ring, highways.gd `TRAFFIC` and south_routes.gd `TRAFFIC`; drawn as MultiMesh instances of fleet_kit.gd's models
  (its `Drawer`: the model within NEAR_MODEL 65 m, traffic_mesh.gd's cheap body beyond; before 5 Dec stand-in saloon, lorry
  and kei boxes). Lanes from roads.gd `lane_offsets` at their absolute offsets (a lane that no longer fits where a deck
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

## Drawn between ticks (17 Dec 2026)
traffic.gd `_process` draws each vehicle between its last two ticks (`ahead` = (interpolation fraction - 1) / tick
rate) rather than carried on past the last one: the player and the vehicles physics moves are drawn between their
ticks too (physics interpolation, CLAUDE.md), so traffic beside you keeps its true gap.
