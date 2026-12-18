---
paths:
  - "scripts/car.gd"
  - "scripts/cabin.gd"
  - "scripts/cabin_decals.gd"
  - "scripts/cabin_screen.gd"
  - "scripts/car_shape.gd"
  - "scripts/car_contour.gd"
  - "scripts/vehicle_tex.gd"
  - "scripts/skid.gd"
  - "scripts/flight.gd"
  - "scripts/vehicles.gd"
  - "tools/showroom.gd"
  - "tools/fit_check.gd"
---
# Vehicles: building, driving, flying, cabins and the fleet

Moved from CLAUDE.md on 16 Dec 2026 (word for word, then corrected that day where it contradicted the code).
Claude Code loads this file when Claude reads or edits a file under `paths` above; the index in CLAUDE.md says
what is where.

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
  are vehicle_tex.gd's (`VTex.skin` and the rest), laid to the mesh's UVs; textures.gd's old `car_skin`, `car_glass`
  painters are still called only for the random numbers they draw.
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
  ducted fans (`_nacelle`). No random numbers. Road cars came to about 2,500-2,800 triangles, facet craft ~6,500 (30 Nov).
  With the cabins, lamps and boxy bodies since, tools/showroom.gd STATS=1 (16 Dec 2026) counts road cars at 11,500-17,700
  (LANCE lowest, RIDGE highest), DUNE RAT 7,700, KESTREL 4,300 and the six aircraft at 16,200-18,900 (PETREL highest).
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

- `scripts/vehicles.gd` - the fleet: nineteen recipes, thirteen ground vehicles and six aircraft (shape tables, colours, wheels (`rim`,
  `tread`, `flares`), greenhouse (`roof`, `greenhouse`, `rear_louvres`), handling,
  extra parts, parking spot, `hill` climbable grade and `rough` off-road ability; aircraft also `jet`, `armour`, `weapons`, `muzzle`). Add or change vehicles here, not in car.gd. Speeds (30 Nov 2026, the user found tops underwhelming and wanted more spread; m/s, x3.6 for km/h):
  LANCE 50, VESPER GT 46, STRIX 44, KESTREL 44, BASTION 40, MARSHAL 38, MERIDIAN 34, DUNE RAT 33, RIDGE 30, BRUNT 29, CARRIER 26, PIP 25,
  LOOP 9 21; hover cars in the air 40-54, on their pods 18-30. Each road car has its own `grip` (26 loose to 34 planted)
  and `slide`, so the BASTION, DUNE RAT and the work vehicles step out sooner and the LANCE, PIP and VESPER hold on. All vehicles are
  original designs with invented names; do not copy real cars or use real brand names. ARCLIGHT,
  HALBERD and SCYTHE (entries 14-16, parked along the street west of the ward's centre at z = -2.4; HARROW, below, is
  the fourth) are `facet` craft: car.gd builds
  them hard-edged (`_half_ring(..., facet)`: light chamfers, chined sill, shoulder crease, spine; `_canopy_ring`;
  flat-shaded panels via `_skin_mesh(..., flat)`; twice the stations along the body) with ducted fans for pods
  (`_nacelle`: faceted shroud, lit fan face, seven blades that turn), about 7,000 triangles each when added (about 17,000
  now, car_shape.gd entry). A recipe's `seed`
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

## Smooth motion (17 Dec 2026)
car.gd opts into physics interpolation (`_init`): the body, its shell, the cockpit camera and the top-level chase
camera (all moved in the tick) are drawn between the last two ticks, so off 60 Hz or on an uneven frame the car and
the view no longer step. `_physics_process` treats a move of over TELEPORT (1 m) since the last tick as a teleport
(`reset_physics_interpolation`), then runs `_drive_tick` (what was `_physics_process`). Measured at 144 frames a
second (/home/claude/motion/smooth.gd, LOWLIGHT_DRIVE=1): the chase camera's frame-to-frame change 1.99 -> 0.004 of
its step, the body against the camera 20.5 -> 0.03 mm a frame. boat_drive.gd does the same (`_boat_tick`).
- Flight ceiling (18 Dec 2026, the user hit the old one): car.gd `CEILING` 3000 m (was 600; bogey.gd's copy matches,
  enemies turn down 50 m under it). HOVER and JET both level off there (a climb from 2960 tops out at 3001 to 3002 m).
  Above about 1 km the smog thins to nothing (its height falloff), so the island reads as a lit map on black water.
