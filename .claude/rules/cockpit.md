---
paths:
  - "scripts/flight_hud.gd"
  - "scripts/cockpit3d.gd"
  - "scripts/cockpit.gd"
---
# The flight HUD and the cockpit

Moved from CLAUDE.md on 16 Dec 2026 (word for word, then corrected that day where it contradicted the code).
Claude Code loads this file when Claude reads or edits a file under `paths` above; the index in CLAUDE.md says
what is where.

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
