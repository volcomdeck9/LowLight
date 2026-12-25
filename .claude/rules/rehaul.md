---
paths:
  - "rehaul/**"
---
# The rehaul test piece (started 23 Dec 2026)

The user found the game janky and asked for a rehaul; agreed: no restart (the systems stay), new features frozen, one
small area rebuilt to the quality wanted, judged, then carried on district by district. This folder is the first scene:
Kiln's night market, on its own, loaded by nothing in the game. Open `rehaul/market/market.tscn`, press F6.

- The look rules in CLAUDE.md for the old picture (no Godot light nodes, ps1.gdshader everywhere, 512 px, ~500 triangles a
  prop) do NOT apply in here. Still in force: grounded palette, wear, invented script, no brands, no fast flashes.
- `source/textures.py` paints the materials (colour, normal, ORM) and signs; `source/build.py` models and lays the scene out
  in Blender (`pip install bpy`) and writes `models/market.glb` + `market.json` (lights, steam, people, walls).
  `market.gd` gives each material name its look and sets lights, fog, probes, people and the walker. Edit the sources
  and rebuild (textures.py <textures folder>, build.py <models folder>, then a Godot import); do not edit the .glb.
- New textures must be imported with mipmaps and VRAM compression, `_n` ones as normal maps (set in their .import).
- Pictures: `SLICE_SHOTS=<name|x,y,z|at|fov lines> SLICE_OUT=<folder>` under xvfb with Vulkan (mesa-vulkan-drivers,
  lvp_icd.json), `--rendering-method forward_plus`; 5-10 s a frame in software.
- Light kinds (build.py `light`): spot (stall lamps, shadows near), lane and fill (skip the lanterns, layer 2; no hot
  reflections), leak (a shade's spill). Clearcoat ignores `light_specular`: not on big flat faces.
- Standing people use the pack idles or "stand"; the hero's idle_look / idle_chill splay these bodies' legs.
- Scripts (24 Dec 2026): market.gd (materials, lights, air, quality, read-out), walker.gd (player and camera: its constants
  are the feel), folk.gd (vendors, diners, browsers, talkers, walkers; arms and heads posed by SkeletonModifier3D over a
  clip), street.gd (vans, rain), noises.gd (sound; `source/sounds.py` makes the files), cloth.gdshader (moving cloth).
- HIGH / LOW is F2 or pad Back (`quality`); SLICE_LOW=1 starts in LOW, SLICE_VAN=<x> stands a van in view for a picture.
  A picture line `name|tp|x,z,degrees|0` is the player's own camera.
- Draw calls: things cast no shadow themselves; `_shade` gives each a one-piece shadow-only copy. At the gate that took
  7,500 draws to about 1,950 and 10 M triangles to 7 M. Not measured on a real graphics card yet.
- Custom shaders in Forward+ deadlock Godot 4.5 on a machine with 4 or fewer worker threads (first frame, 0% CPU): in a
  2-core container put `[threading] worker_pool/max_threads=16` in an untracked override.cfg.
- Test: `tools/tests/market_walk.gd` (headless, `--fixed-fps 60 -s`): walks, hurries, bumps the stalls, follows the
  walkers for 90 s; ends "MARKET OK".
- Movement (24 Dec 2026, `rehaul/market/motion.gd`, used by walker.gd and folk.gd). Over the clip run, in this order: Torso
  (back and head), Hands (reach, wrist, fingers, a tool), Legs (a planted foot stays where it was put; standing, a foot
  more than 9 cm or 24 degrees out steps, one at a time; moving, past 15 cm it steps early). walker.gd turns idle, walk,
  run and sprint into loops that start on the same foot (`Motion.cycle`) and mixes them by speed in an AnimationTree, so
  hero.gd's `play` / `move` and its own foot and arm passes are NOT used there. Turns are a spring (`SPIN`, `SPIN_MOST`).
- folk.gd: a vendor's work is a list of beats in `_beat` by trade and job (where the tool's tip goes, how long, how long it
  stays); a new trade needs a case there and a line in `TOOLS` / `LEFT`. How people move draws from `_moves`, never from
  `_rng`, or everyone's looks reshuffle. Layers run only in front of the camera within `NEAR`, feet within `FEET`, clips
  stop behind the camera: with that the crowd costs what it did without the layers.
- To measure a foot, read bones in `Skeleton3D.skeleton_updated`: outside it `get_bone_global_pose` is the clip alone.
