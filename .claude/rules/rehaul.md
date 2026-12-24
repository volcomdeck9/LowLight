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
- Not measured on a real graphics card yet: about 7,500 draw calls and 10 M triangles a frame with shadows at the gate.
