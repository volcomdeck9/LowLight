# Grit pass: renderer notes (30 Nov 2026)

Replacement text for CLAUDE.md, written by the renderer half of the grit pass (branch grit-render). The palette half
documents its own files. Merge these into CLAUDE.md and delete this file.

## Layout entries (replace / add)

- `project.godot` - ... `[shader_globals]` declares the grit pass's globals (gr_quality, gr_detail, gr_lp0..5,
  gr_lc0..5); lighting.gd sets them at run time. A shader that reads a global needs it declared there.
- `scripts/lighting.gd` - `world.lighting` (made in world.gd's `_ready` after `_push_lights`, before the effects): the
  grit pass's plumbing. Reads the built world, changes nothing in how it is built. (1) Per-pixel lights: every frame
  it picks the PIXEL_LIGHTS (6) lights that matter most to the camera (nearest to a point AHEAD 6 m in front of it;
  a light's distance is divided by the square root of its brightness) from a 32 m grid over the island's pool and
  the ward's 96 (inside a bought home: that home's live lights) and writes them to the globals gr_lp* (xyz, w = share)
  and gr_lc* (colour). A light's share eases from 1 to 0 over BAND (4 m of score) before the cut, so lights hand
  over between per-pixel and per-vertex without a pop. (2) Materials: one walk over the 3D view's tree at setup, then
  every MeshInstance3D added later (SceneTree.node_added, handled next frame) whose material is ps1.gdshader gets its
  derived normal map (normals.gd) and strengths by kind (`KIND_*`: ground, wall, small (<256 px) texture, interior:
  normal_strength, detail, gloss). Self-lit materials (emission, the ward's signs) and the island keys in FLAT_PREFIXES (`road_stripe<n>`, the
  road and deck edge stripes) stay flat. Grime is per material:
  on while every mesh drawn with it is scenery (not under a CharacterBody3D, RigidBody3D, Skeleton3D, combat, strays,
  foot, vfx, outside the world, in Housing or `world.indoors`), `grime_floor` = the lowest point of those meshes.
  (Instance uniforms were tried: the city has more instances than the instance-uniform buffer holds.) (3) The detail
  grain: 256 px, value noise + cellular mottle + pores + scratches, painted once into user://texcache/detail/.
  (4) `Game.lighting_high` -> gr_quality. `ground_textures(world)` lists the ground (road, paving, deck tiles,
  fl_yard, kn_yard: `GROUND_KEYS`); vfx.gd's wet list uses it. `LOWLIGHT_GRIT_STATS=1` prints the walk's time,
  materials and normal maps made / read.
- `scripts/normals.gd` - normal maps derived from albedo: brightness is height (Image.bump_map_to_normal_map, BUMP 3),
  mipmapped; memory cache per texture, disk cache user://texcache/normals/<md5 of the pixels>_<VERSION>.png (a
  repainted texture gets a new map; other versions are pruned). Strength is the material's `normal_strength`, not
  baked. Headless makes none. Cold: ~300 maps; warm start reads them (about 0.5 s with the walk).
- `scripts/world.gd` - `mat(tex, uv, tint, emission, alpha_cut)`: `alpha_cut` > 0 makes a cut-out material on
  `SHADER_CUT` (shaders/ps1_cut.gdshader, the same body with PS1_CUT defined: texels with alpha under `alpha_cut` are
  discarded, and alpha no longer marks self-lit pixels, only `emission` does). A separate variant because a discard
  anywhere in a shader costs every material using it early depth testing. A material made by hand for a cut-out sets
  `shader = world.SHADER_CUT` and `alpha_cut`. Normal maps, grain and grime work on cut-outs as on any material.
- `scripts/settings.gd` - ... rows now end with LIGHTING (HIGH / LOW, `Game.lighting_high`).
- `scripts/game.gd` - ... `lighting_high` (saved; saves without it load HIGH). `CHEAT_DEFAULTS` has `perf`.
- `scripts/main.gd` - ... the performance readout (`perf`, top right, CHEATS: PERF READOUT): FPS and 1% low over the
  last PERF_WINDOW 5 s, frame time and CPU process time, draw calls and primitives of the 3D view
  (`view3d.get_render_info`), the LIGHTING setting and the place (`_place_name`: indoors, an outlands district,
  the Heights, the island zone). Updated every PERF_EVERY 0.25 s; frame times kept only while it is on.
  `LOWLIGHT_GRADE=off` switches the colour grade off for comparison pictures.
- `scripts/phone.gd` - ... CHEATS has PERF READOUT (switch `perf`).
- `shaders/ps1.gdshader` - the surface shader (since the grit pass a header over `ps1_body.gdshaderinc`, which
  `ps1_cut.gdshader` shares with PS1_CUT defined for cut-outs): smooth filtered texture, per-vertex lighting from the material's light
  list, smog (thinner with height; lit pixels carry further), optional texture scroll, and the grit pass: on LIGHTING
  HIGH (`gr_quality` 1) the six lights in gr_lp*/gr_lc* are lit per pixel (same wrapped falloff as the vertex light,
  thrown down into a pool under a light overhead (`POOL`), Blinn highlights by `gloss`, much stronger on wet ground and
  sharper in puddles, capped at 0.6) with the normal map (`normal_tex`, `normal_strength`; tangent frame from screen
  derivatives, so meshes need no tangents) and the vertex loop leaves out each one's share (it matches a light by
  position, only for lights in range); the detail grain (`gr_detail` in world space, DETAIL_TILE 0.6 m, `detail`,
  fading out between 8 and 25 m); and on both settings wall grime (`grime`, `grime_floor`: darkening over the first
  1.6 m above the floor with an uneven splash line, and faint vertical streaks; never on self-lit pixels) and wet
  ground (`wet`): darker, puddles from world-space noise that are darker still and flat (no bump), highlights from the
  per-pixel lights in their own colour, and the mirrored-light streaks as before. Roofed ground (`dry_mask` red below
  `dry_below`, green from there to `dry_below2`) keeps SHELTER_DAMP (0.4) of the wetness and no puddles.
- `shaders/post.gdshader` - ... then the colour grade (`grade`, 1 = on): saturation compressed on dull surfaces
  (`grade_sat` 0.72; bright saturated light keeps its own), a toe that lifts the deep shadows (`grade_lift`) paid for
  by slightly lower mids (`grade_pull`) so the mean does not rise, a soft shoulder above 0.8, teal into the shadows and
  sodium warmth into the highlights (`grade_shadow`, `grade_high`). Rain, flash and vignette come after it.
- `scripts/vfx.gd` - ... wet streets: the ground's materials (lighting.gd `ground_textures`) get `wet` and the dry mask:
  one RGBA texture over the Crown and a 500 m square round Kiln Stack, DRY_CELL 2 m a texel: red where a deck roofs
  the ground (the Crown's tiles, exact; Kiln's Midline, sampled from the districts' `sheltered`), green where the
  Skyline roofs the Midline.

## Rules for the look (lines that change)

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
