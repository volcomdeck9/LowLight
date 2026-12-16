# Kit try (16 Dec 2026, branch try/psx-kit-test)

The question: can LOWLIGHT tap into a free PS1 shader plugin and a free building kit instead of building its own?
Tried on one small block outside the game. Verdict: no to both as they stand. Nothing here is used by the game:
project.godot and every game script are unchanged on this branch, and deleting the branch removes all of it.

## What is on the branch
- `addons/psx_visuals_gd4/` - "PSX Visuals - GD4 Port" (snotbane and scolastico, MIT, commit 9668c20) as shipped. NOT
  enabled in project.godot.
- `models/kits/kenney_city/` - seven models and the colour map from Kenney's city starter kit (CC0). A stand-in: the
  Retro Urban Kit could not be downloaded in the session that ran this (kenney.nl, itch.io and opengameart.org were
  not reachable, only GitHub), so the look verdict below is for this kit, not that one.
- `scenes/tests/kit_block.tscn` + `scripts/tests/kit_block.gd` - the block: 16 kit buildings round a crossing, four looks
  on keys 1-4 (plugin, the game's shader clean, the game's shader with `retro`, as imported), flown with the HOVER
  layout. How to run it and its picture hooks: the script's top comment. `KIT_SELFTEST=1` prints "KIT SELFTEST: OK".

## The plugin
1. It does not follow the camera. Its vertex snap, fog distance and texture warp are worked out from VERTEX inside
   `vertex()`, which its comments take to be view space. In Godot 4 that is model space (the engine applies the
   modelview matrix after the shader's vertex code unless `skip_vertex_transform` is set:
   drivers/gles3/shaders/scene.glsl). Seen in pictures: fog set to 40-90 m showed none on a block 55-150 m from the
   camera, and fog set to 0.45-1.6 faded every building toward its own roof whatever its distance; a large snap bent
   the meshes into the same shapes from two camera positions. So no wobble as you move, and its distance fog does not work.
2. Switched on over the real game (its two autoloads and six globals, as its setup writes them): the picture did not
   change (mean difference 0.34 of 255 against the same view without it: the moving things). The game draws through
   `material_override`, which the plugin's surface swap sits under, and its dither layer draws under the game's
   canvas. The same boot logged 7,172 "material is null" engine errors and 89 script errors (it reads `.mesh` on
   every MultiMeshInstance3D: traffic, parked cars, effects).
3. It is lit by Godot light nodes only. LOWLIGHT has none (rule: lights are the ward's list and the island pool), so
   anything on its shaders would not be lit by the city.
4. It adds two `class_name`s (Psx, RayShadowCaster); the convention here is none.
5. LOWLIGHT already has this treatment, and a better one for a flying game: `retro` in ps1.gdshader and
   post.gdshader (screen-space snap, mild texture swim, the 320x240 dither grid), switched off since 29 Nov
   ("THE PICTURE IS CLEAN"). Look 3 in the test scene is that switch.

## The kit
1. It goes through the pipeline. Look 2 is the kit on ps1.gdshader with a light list, no StandardMaterial3D: imports
   with no errors, 196-834 triangles a building, the block 8,628 triangles.
2. It breaks the palette rule. 35% of its surface area is over HSV saturation 0.25 and 24% over 0.35 (four of the
   five buildings: 32-54% over 0.25); mean value 0.64 against "mid-to-dark". Measured from the models' UVs.
3. Nothing is painted. One 512 px atlas of flat colour swatches: no brick, glass, dirt or wear, so the grit pass's
   normal maps and grain have nothing to work on.
4. Scale and build. Tiles are 1 unit (shown at 14 m), buildings two to four storeys, toy proportions beside 40-200 m
   towers. Each tile is a node and a draw call (25 for the block); the city merges scenery per material per chunk.
5. Beside the game (pictures from the session: the kit block next to Crown Avenue) it reads as the "kids' cyberpunk"
   the grit pass was made to get away from.

## If a free kit is wanted later
The way that fits is the one the guns and the vending machines took: a `tools/bake_*.gd` step that takes the meshes,
repaints them to the palette at 512 px and writes `.res` files drawn through `world.mat()` in the batches. That
suits props (street furniture, interiors, vehicles' parts) far better than buildings, which here are generated on
the street lattice with their ground floors, facades and roofs.

## Checks run
Godot 4.5.1, opengl3 under xvfb. Import: no errors. The game on this branch (Crown Avenue, 90 frames): no script
errors, and no game file differs from main. Test scene: four looks rendered at street level and from the air, self-test OK with no
errors on a real renderer.
