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
(on foot or at the controls of a vehicle, even in the air; time stops): W/S select, E or Enter choose, Esc back, Tab puts it away.
Gamepad (any standard pad, used alongside keyboard and mouse): left stick move/steer, right stick
look (on foot), RT/LT gas/brake (driving and HOVER read only the triggers, actions `drive_gas` / `drive_brake`; the stick no longer throttles; on foot RT still walks forward when no gun is out, LT does not walk backwards), A or RB jump/handbrake, LB or stick click
run (in HOVER RB climbs, LB descends and A drifts: table below), X use, Y view, D-pad up or Back phone, Start free mouse. In menus: D-pad (or left-stick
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

## Where the details are
The rest of the notes are in `.claude/rules/`, one file per part of the game (moved there on 16 Dec 2026, so a
session no longer loads all ~290 KB, and corrected that day where they contradicted the code). Claude Code loads a file when Claude reads or edits one of the paths in
its header. Any other agent, or a task that only runs Godot: read the file for that part first. Add new notes to the
file for the part they concern (or a new file with its own `paths`), and keep this file to what every session needs.
One rule from a part's entry applies everywhere: a new CC BY asset gets a line in CREDITS.md (combat.md, foot.gd).

| File | Covers |
|---|---|
| `app.md` | `project.godot`, `main.tscn`, main.gd, title.gd, settings.gd, game.gd (the `Game` autoload: clock, money, health, reprint, saves, `BINDINGS`), music.gd, sfx.gd, feel.gd (camera shake and pad rumble), storm.gd (lightning and thunder) |
| `world.md` | world.gd (Tallow Ward, courier work, `summon_vehicle`), contracts.gd, heat.gd, patrol.gd, home.gd (the penthouse) |
| `city_plan.md` | island.gd (lattice, districts, towers, the city plan audit), boulevards.gd, downtown.gd, upper.gd (the Crown deck), avenues.gd |
| `city_dressing.md` | deck_fronts, facade_kit, street_kit, roof_kit, roof_pass, deco_kit, gantries, streets, plates, stalls, groundfloor, facades, facades_hd, detail, vending, textures, textures_hd, doors |
| `sea.md` | sea.gd and sea.gdshader (waves, shore and light maps, wakes) |
| `roads.md` | roads.gd (route table, supports, the road audits), expansion/highways.gd (the junctions), terrain.gd, heights.gd |
| `outlands.md` | scripts/expansion/ overview: plan.gd numbers, outlands.gd registry, the pieces |
| `flats.md` | saltflats.gd, flats_props.gd, flats_hangar.gd (HANGAR 07), flats_tex.gd |
| `kiln.md` | kiln.gd, kiln_ground.gd, kiln_decks.gd (+ build, sky, helix), kiln_routes.gd |
| `south.md` | piece 3: south_routes.gd, southshore*.gd, downs*.gd, south_crowd.gd |
| `story.md` | scripts/story/ (west shore, Pike, Roan, the market, the Clinkers, the clinic, Miren), cast.gd, cast_sim.gd, talk.gd, act1.gd |
| `traffic.md` | traffic.gd, traffic_mesh.gd, fleet_kit.gd, fleet_parked.gd |
| `player.md` | player.gd, hero.gd, gestures, smoking, cig_machines.gd, and the hero/animation tools (swap_hero, hero_paint, import_anims, ...) |
| `fishing.md` | fishing.gd, fish_data.gd, fish_mesh.gd, fishing_ui.gd, tackle.gd |
| `boats.md` | boats.gd, boat_kit.gd, boat_tex.gd, marina.gd, boat_drive.gd, tools/boatroom.gd |
| `vehicles.md` | car.gd (driving, lamps, noses, boxy bodies, hover), cabin.gd, car_shape.gd, car_contour.gd, vehicle_tex.gd, skid.gd, flight.gd (JET), vehicles.gd (the fleet), tools/showroom.gd |
| `combat.md` | weapons.gd, combat.gd, foot.gd, strays.gd, enemies.gd and on-foot combat, bogey.gd, and how to extend air combat |
| `cockpit.md` | flight_hud.gd, cockpit3d.gd, cockpit.gd |
| `ui.md` | computer.gd, phone.gd (apps, MAP, CHEATS), tips.gd, poker.gd |
| `housing.md` | scripts/housing/ (homes, garages, listings, pricing, build, shade, wear, window views, shapes, furniture, fit-out, catalogue, dressing) |
| `people.md` | npc.gd, crowd.gd, city_crowd.gd and the district crowds, people.gd, tools/bake_people.gd |
| `rendering.md` | ps1/sky/post shaders, mainland.gd, lod.gd, vfx.gd, and the grit pass (lighting.gd, normals.gd, the palette and neon clean-up records) |
| `sound.md` | music.gd moods and tracks, sfx.gd sounds, engines and ambience |
| `testing.md` | test and picture hooks (`LOWLIGHT_*`), camera points for every district, the test folders, the Steam Deck export, `tools/layout_dump.gd`. Read it before running Godot |
| `rehaul.md` | rehaul/ (the new-look test scene: its own rules, Blender and texture sources) |
| `performance.md` | per-frame savings (resting cars, far boats) and the profilers |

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
  4x MSAA, thin rain. The old treatment survives only behind switches nobody sets: `retro` in ps1.gdshader (the
  vertex snap on `snap_res` 320x240, texture swim at `affine` 0.3) and post.gdshader (15-bit colour, dither, scanlines
  and blocky rain on its 320x240 `grid`), `VFX_RETRO` in vfx_common.gdshaderinc (the effects' snap and chunky cell).
  The cockpit was redone in the clean style on 30 Nov, then as a 3D model (cockpit3d.gd). Smooth filtering shows up
  every low-resolution texture as a blur, so the repaint to 512 px matters more now (on 29 Nov the worst were the
  interiors, the ward's walls and the stall kit; interiors are 512 since 5 Dec, housing.md `interior_tex.gd`).
- Doors people use are doors.gd: a painted leaf (`Doors.leaf("flat" | "lift", trim)`) on the usable body plus
  `Doors.frame(...)`. Do not stand a textured block in for a door.
- Every 3D surface uses `ps1.gdshader` (or its cut-out twin `ps1_cut.gdshader`) through `world.mat()`. No
  StandardMaterial3D. The exceptions are the sky (sky.gdshader) and the water (sea.gdshader: the sea and the Heights'
  reservoir, through sea.gd), which share the smog's colour and maths, and a few layers that are not surfaces: the
  effects (`vfx_*.gdshader`, rendering.md), the window views' city_view.gdshader (housing.md), the interiors' shadow,
  AO and wear multiply layers (housing shade.gd, wear.gd) and the full-screen post.gdshader. Water stays near black: deep colour and foam are grey-teal, never blue; its colour is reflected light.
- The target (since 29 Nov) is late PS1 / early PS2 shapes in the clean picture: low-poly meshes with real shape and
  512x512 textures. Everything already built is being upgraded to it. Environment textures are being repainted
  from 64x64 to 512x512 (textures_hd.gd; the painters there went from 256 to 512); plain-colour textures stay 32x32,
  the people's outfits and faces are 256. Nothing larger than 512x512, except the cabins' one shared 1024 decal sheet
  (cabin_decals.gd). Every texture has mipmaps (textures.gd `_finish`; `_finish_far` does the same): without them a
  skyline of lit windows sparkles and glares. Painting 512 px in GDScript is slow: call textures_hd.gd painters through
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
- Large meshes must be subdivided (about every 2 m; `world.box` does this) or the per-vertex lighting looks wrong up
  close (LIGHTING LOW has nothing else).
- New static scenery goes through `detail.gd`'s batches (ward) or `island._box` (rest of
  the island), not one node per object; only things the player must collide with get their
  own node in the ward, and island collision is one body per chunk.
- Props up to ~500 triangles (it was ~100 until 29 Nov): spend them on silhouette and edges (bevels, rounded
  parts, recesses) that read at a distance, not on detail a texture can carry. Merged into batches as before. Characters are shown at full detail with smooth
  animation (coarse LODs and stepped animation were tried and looked broken): the street people, the cast, enemies and
  the player's body are the user's Ink Ribbon pack bodies (~950 triangles each, people.md); the girl in the penthouse
  is still the old 95k-triangle model. They get a brighter base light (`ambient` 0.95: people.gd, hero.gd, world.gd
  `_npc_look` and `_spawn_roommate`); enemies use 0.3 (enemies.gd).
- The 3D view is drawn at the window's own size (main.gd `VIEW_SIZE` 1280x960 to start, at most `MAX_VIEW_H` 1440
  tall; the Steam Deck 1280x800 with 2x MSAA, testing.md) with 4x MSAA. HUD text is drawn at window resolution on top.
  The fixed grids of the pixel days (`snap_res`, post.gdshader `grid`, `vfx_cell`'s 240 rows) act only under the retro
  switches; post.gdshader still spaces its thin rain from `grid`. A new screen-space effect works in the view's own
  pixels. The cockpit is a 3D model with live screens (cockpit3d.gd, cockpit.gd).
- Terrain (terrain.gd) is the one exception to "about every 2 m": it uses a 4 m grid (its materials' lower
  `affine`, 0.15 to 0.2, matters only under `retro`).
- Ground materials (road, paving, deck tiles) carry `wet` (vfx.gd, which takes its list from lighting.gd
  `GROUND_KEYS`: see "New ground textures" above). Effects added to the frame (holograms, beams, glows) stay faint: they
  must not raise a view's mean brightness (check before/after with `LOWLIGHT_VFX=off`).
- No flashes faster than about 3 a second over large parts of the screen; flicker stays on small signs.
- Raised roads keep grades at 10% or less: car.gd follows the floor's slope and lowers the
  tilted body (`_climb_rate`, `_sag`) but is only tested up to that. Slopes now pull on cars:
  LOOP 9 (the bus) climbs 8.5% at 13.5 of its 14 m/s and stalls from a standstill at about 22 degrees.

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
- Physics interpolation (17 Dec 2026, project.godot) is on only where it is opted into: main.gd turns it off for the
  tree, and the player, car.gd, boat_drive.gd and boats.gd's boats turn it on (they move in `_physics_process` and are
  drawn between their last two ticks). Something new that physics moves and the player watches opts in the same way;
  anything moved in `_process` stays off (drawn between ticks, a per-frame move lands unevenly). After a teleport call
  `reset_physics_interpolation()` (the player and vehicles also treat a jump of over 1 m between ticks as one). The
  player's camera is top-level and placed every frame (player.gd `_frame_camera`): set `cam_pos` / `cam_rot`, not
  `cam.position` / `cam.rotation`.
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
Every hook, camera point and test folder for this section is in `.claude/rules/testing.md`: read it before running
Godot for a test or a picture.
