# LOWLIGHT (working title)

Single-player life sim in a neon sci-fi dystopia, rendered in a PS1 style.
Engine: Godot 4.4+ (developed against 4.5), GDScript. Read DESIGN.md for the game design.

## Run
Open the folder in Godot and press F5. Controls: WASD, Shift, Space, E, Esc; C switches
view in the hover car.

## Layout
- `project.godot` - window is 1280x960; the 3D view renders at 320x240 (see main.gd).
- `scenes/main.tscn` - one Control node. Everything else is built in code.
- `scripts/main.gd` - SubViewport setup, HUD, input routing, debug hooks.
- `scripts/game.gd` - autoload `Game`: clock, credits, hunger, energy, rent, save file.
- `scripts/world.gd` - generates the district (Tallow Ward), the apartment interior, props,
  lights, courier job. Interiors are built far outside the ward (see `APT`) and reached by
  door teleports (`world.teleport`).
- `scripts/detail.gd` - the detail pass, run after the district is built: kerbs, road
  markings, street lamps, shopfronts and awnings, facade units and pipes, blade signs,
  rooftops, street furniture, lanterns, footbridges, alley junk, apartment extras. Uses
  its own RNG (so it never changes the layout) and merges static boxes into one mesh per
  material (`_box`). Add new set dressing here.
- `scripts/player.gd` - first-person controller, interaction raycast, getting in and out
  of the car.
- `scripts/car.gd` - builds and drives one vehicle from a recipe: body and canopy skinned
  from cross-section tables, shared neon trim, chase camera. Ground cars keep momentum
  (`vel`) separate from heading; sideways grip drops when the tyres let go (handbrake or a
  hard throw), which is the drift. Hover flight is in `_fly`. Its textures
  (`car_skin`, `car_glass`, `car_tail`, `car_wheel` in textures.gd) match the mesh's UVs.
- `scripts/skid.gd` - shared tyre marks and smoke (two MultiMeshes) for sliding cars.
- `scripts/flight_hud.gd` - heading tape, speed and altitude readouts and cockpit horizon,
  drawn while piloting the hover car.
- `scripts/vehicles.gd` - the fleet: eleven recipes, ten ground vehicles and one hover car (shape tables, colours, wheels, handling,
  extra parts, parking spot). Add or change vehicles here, not in car.gd. All vehicles are
  original designs with invented names; do not copy real cars or use real brand names.
- `scripts/computer.gd` - the apartment computer, a cyberdeck console (STATUS and POKER
  modules) drawn with `_draw` and driven by keys forwarded from main.gd. Its palette,
  chamfered panels, brackets and meters follow the user's "Exosuit Command Deck" artifact;
  keep new modules in that style. Fonts are in `fonts/` (Chakra Petch, IBM Plex Mono, OFL).
- `scripts/poker.gd` - five-card draw (Jacks or Better) rules and hand scoring.
- `scripts/npc.gd` - street characters, currently switched off (`NPCS_ENABLED` in world.gd; the
  code, model and animations are all still here). When on: `models/character.fbx` (Mixamo rig plus the dance)
  with `models/character_painted.res` as the mesh. Walkers follow the street grid using a
  walk loop from `models/anims/`; a few dancers stand on the spot. Looks (outfit, hair and
  skin tints) are materials made in `world._spawn_npcs`.
- `tools/paint_character.gd` - bakes vertex colours and outfit/hair masks (in UV2) onto the
  character from the two reference views in `tools/ref/`, writes `character_painted.res`.
  Rerun it after changing the FBX or the reference images.
- `tools/extract_walks.gd` - turns Mixamo walk FBX files into small on-the-spot loops in
  `models/anims/`. The source FBX files are not in the repo.
- `scripts/textures.gd` - procedural textures (walls, road, paving, wood, plaster, fabric,
  panels, screens, signs, shopfronts, awnings, vending machines, vehicle skins).
- `shaders/ps1.gdshader` - vertex snap, affine UVs, vertex lighting, fog.
- `shaders/post.gdshader` - 15-bit colour and dithering on the low-res view.

## Rules for the look (do not break these)
- Every 3D surface uses `ps1.gdshader` through `world.mat()`. No StandardMaterial3D.
- Environment textures are 64x64; character and plain-colour textures are 32x32.
  Nothing larger than 64x64. Nearest filtering, no mipmaps.
- Texture alpha 0 means "self-lit pixel". Use it for windows, screens, stripes.
- No Godot light nodes. Lights are entries in `world.add_light()` (max 96, and the shader's
  `MAX_LIGHTS` must match), applied per vertex. Props and neon signs use the first 64;
  street lamps use the rest. Characters only read the first 64 (`light_cap` meta).
- Large meshes must be subdivided (about every 2 m; `world.box` does this) or lighting
  and texture swim look wrong up close.
- Texture swim is deliberately mild (`affine = 0.3` in the shader). Full strength (1.0)
  was tiring in first person.
- New static scenery goes through `detail.gd`'s batches, not one node per object; only
  things the player must collide with get their own node.
- Keep props low-poly (under ~100 triangles). The character is the exception: a 95k
  triangle model shown at full detail, with smooth animation, no vertex wobble and a
  brighter base light (set in `world._spawn_npcs`). Coarse LODs and stepped animation
  were tried and looked broken.
- The 3D view stays at 320x240. HUD text is drawn at window resolution on top.

## Conventions
- Interactable objects are StaticBody3D with two metas: `prompt` (Callable -> String)
  and `action` (Callable). The player raycast finds them.
- No `class_name`; scripts reference each other with `preload`.
- World generation uses a fixed RNG seed so the district is identical every run.
- Game state lives only in `Game`. Add new stats there and to save/load.

## Testing without a screen
`LOWLIGHT_SHOT=/tmp/out.png LOWLIGHT_CAM="x,y,z,yaw" godot --path . --rendering-driver opengl3`
saves a frame after 60 frames and quits. `LOWLIGHT_PC=1` opens the computer, `LOWLIGHT_PC=poker` opens the poker module and
`LOWLIGHT_DRIVE=n` starts in vehicle n (add `LOWLIGHT_ALT=30` to start the hover car in the air,
`LOWLIGHT_VIEW=chase` for its outside view).
