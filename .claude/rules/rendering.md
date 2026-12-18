---
paths:
  - "shaders/**"
  - "scripts/lighting.gd"
  - "scripts/normals.gd"
  - "scripts/mainland.gd"
  - "scripts/lod.gd"
  - "scripts/vfx.gd"
  - "scripts/vfx_steam.gd"
  - "scripts/vfx_jet.gd"
  - "scripts/textures.gd"
  - "scripts/textures_hd.gd"
  - "scripts/facades.gd"
  - "scripts/facades_hd.gd"
  - "scripts/groundfloor.gd"
---
# Rendering: shaders, the grit pass, effects, the mainland and LOD

Moved from CLAUDE.md on 16 Dec 2026 (word for word, then corrected that day where it contradicted the code).
Claude Code loads this file when Claude reads or edits a file under `paths` above; the index in CLAUDE.md says
what is where.

- `shaders/ps1.gdshader` - the surface shader: smooth filtered texture, vertex lighting, the driven vehicle's headlight beam and brake glow (`lamp_px`, see car.gd lamps) (vertex snap and affine UVs only with `retro`), smog (thinner with
  height; lit pixels carry further), optional texture scroll; since 30 Nov per-pixel lights, normals, grain, grime and wet
  (see "The grit pass" below).
- `shaders/sky.gdshader` - the sky: haze, city glow, clouds, lightning, and a far city on the horizon (thickest to the
  east, the penthouse's view). Its `haze` is set from `World.FOG` so distant buildings fade into it. `style` picks the
  night (main.gd `SKY_STYLE`, 30 Nov: 2): 0 the old ringed planet and moon, 1 aurora curtains over the eastern sea,
  2 a nebula round the galaxy's core with shooting stars, 3 the orbital ring arching across the sky (lit stations,
  ships, the planet's shadow); 1-3 share the galaxy band (`galaxy`) and fine starfield (`starfield`). The phone's
  CHEATS row NIGHT SKY cycles them in play (not saved); `LOWLIGHT_SKY=n` for pictures. Sky-only pictures in a few
  seconds: /home/claude/skytests/sky_shot.gd (STYLE, VIEWS="yaw,pitch;...", OUT).
  Lightning (17 Dec 2026): storm.gd (main.gd's child Storm) decides when (a chance every 7 s, 45% strike, as the
  shaders' own clock did) and sets `bolt_age` (s since the strike; 99 none) on this and post.gdshader and `bolt_at`
  (where in the cloud deck) here, so sfx.gd can play the thunder. LOWLIGHT_SHOT pictures get no strikes.
- `shaders/post.gdshader` - the full-screen pass: the grade, then thin rain streaks (off indoors) on a grid three times
  finer than `grid` (320x240). 15-bit colour, the ordered dither, scanlines and blocky rain on the chunky grid run only
  with `retro` (off; the 29 Nov clean picture).
  Screen touches set by vfx.gd: `fringe` (red/blue split toward the corners), `flash` (the sky's
  lightning lights the top of the frame), `vignette`, `scanlines`.
- `scripts/mainland.gd` - (4 Dec 2026) the far megacity east across the water as geometry (`Mainland`, made after
  the marina): ~3,000 plain towers (1-3 tiers, island facade textures read from `island.defs`, a red beacon over
  150 m) on a land slab in an arc round due east, R_IN 4000 to R_OUT 5700 m from `island.centre`, always outside
  AIRSPACE. ~38,000 triangles in SECTORS meshes, no collision, no lights (own AMBIENT; the smog hides it low down,
  it reads from altitude). Own RNG (SEED); every lot draws its numbers built or not. sky.gdshader's painted
  mainland stays behind it and fades out above 120-320 m (POSITION.y). Cameras' far plane is 7000 (was 1400) and
  the sea grid reaches 7000 for it. `LOWLIGHT_MAINLAND=off`, `LOWLIGHT_MAINLAND_STATS=1`. Its towers use MAX_FACES (4) facade textures, spread through the city's list (each was a draw call per sector;
  the face draws are unchanged, so no number moves).
- `scripts/lod.gd` - (4 Dec 2026) distance detail, run after lighting.gd and before vfx.gd: every static ArrayMesh
  batch wider than MIN_SPAN with no visibility range of its own gets one by its mean triangle area (sampled):
  under FINE and lower than LOW -> NEAR (420 m), under BIG -> MID (950 m), else always drawn (facades, roads,
  roofs, paving: subdivided ~2 m, so their triangles are big). Glowing batches (emission) never go NEAR. Skips
  moving bodies, the Sea and the Mainland. No RNG (layout dump identical). `LOWLIGHT_LOD=off`,
  `LOWLIGHT_LOD_STATS=1` (counts), `=2` (each batch: key, parent, mean area, triangles, height).
  Flight limits: car.gd / bogey.gd CEILING 600, island.gd / plan.gd AIRSPACE 3000; the sea bed's box follows AIRSPACE.
- `scripts/vfx.gd` - every visual effect, one node (`world.vfx`, made last in world.gd's `_ready`), reading the
  finished world and never changing how it is built: wet streets (sets `wet` and the Crown's `dry_mask` on
  road/paving/deck-tile materials, found by texture), neon life (one sign material in 8 flickers, one in 12
  drifts in colour, tower beacons blink), steam (one pooled MultiMesh of smoke wisps from noodle counters,
  street ironwork and rooftop stacks, the nearest 14 vents within 80 m; also car spray, a faint low mist that is gone
  in half a second, and aircraft downwash),
  five holograms (Crown plaza figure, Spire banner, market koi, harbour emblem, ward banner; textures
  `Tex.holo_*`), three searchlights, strobes on the air traffic and tallest towers, thruster glow, and
  the post-pass settings. The puffs themselves (steam, spray, downwash: one MultiMesh ring buffer) are `scripts/vfx_steam.gd`,
  which weapons.gd also uses for smoke. Street steam rises only from ironwork that is drawn: island.gd's and
  detail.gd's `_street_iron` record each grate and manhole (`island.iron`, world meta "ward_iron"), and a hash of
  its position picks one manhole in MANHOLE_ONE_IN and one grate in GRATE_ONE_IN (none under a low ramp or an
  avenue's pavement); never from bare road (30 Nov 2026, the user). A vent with nothing drawn under it (rooftop stacks, Kiln's tenement roofs: `_emitter`'s `stack` height) gets a
  vent pipe and cowl from vfx_steam.gd `build_stacks` (two MultiMeshes). `puff(..., rise, grow)` scales one puff's climb
  and spread; the wisps are `smoke_tex()` (512 atlas of four, FastNoiseLite, cached in user://texcache/smoke/;
  `Tex.puff` still runs for its RNG draws). Engine exhaust (part of "vehicle") is
  `scripts/vfx_jet.gd`: a plume per nozzle in a recipe's `engines` (outer flame in the craft's glow colour, white-hot
  core, flare disc; `shaders/vfx_flame.gdshader`), short in HOVER, growing with speed in JET, long with shock diamonds
  and a violet fringe on boost (the length rides a spring, so lighting the boost overshoots), sputtering when disabled;
  lift fans blow a short plume down while folded flat in the air. Parked craft draw none. `LOWLIGHT_JET=1` (with
  `LOWLIGHT_DRIVE` and `LOWLIGHT_ALT`) starts an aircraft in JET mode, `=boost` holds the boost; /home/claude/htests/
  exhaust_shot.gd frames a craft from behind-quarter (CAR, MODE hover|jet|boost, SIDE, OUT). Tune in its const block; `set_enabled(name, on)` switches one effect;
  `sheltered(p)` says where the deck keeps the rain off. Add an effect: a name in `EFFECTS`, a `_build_`
  function called from `setup`, a branch in `set_enabled`. Add steam vents in `_plan_emitters`.
- `shaders/vfx_*.gdshader` - the effects' shaders, all sharing `vfx_common.gdshaderinc` (ps1's smog; its vertex snap
  and the 240-row chunky cell only with `VFX_RETRO`, off; `vfx_bayer` on `vfx_cell` is a screen-door dither on the
  view's own pixels, used by vfx_flame's ragged tip and vfx_holo's scan lines): `vfx_puff` (puffs moved by the shader from their birth time: one of four noise wisps from vfx_steam.gd
  `smoke_tex`, turned and lit top-left, read twice counter-turning so the detail churns, thin parts eroded as it ages,
  smooth alpha, soft edges against the scene's depth (`skip_vertex_transform`: VERTEX is the billboard in view space);
  the instance basis carries size, rise and spread),
  `vfx_glow` (camera-facing lights, blinking per instance, never under 1.6 pixels), `vfx_holo` (additive mask
  with scanlines, sweep and glitch tear), `vfx_beam` (additive cone), `vfx_flame` (engine plumes, see vfx_jet.gd).

## The grit pass (30 Nov 2026)
The user: the game "reads as a kids' cyberpunk game"; he wants grounded, adult, low-budget cyberpunk without a big rise
in graphics cost (he plays on a Steam Deck too). Three parts: the palette (textures and colours), the neon clean-up, the
renderer. Their rules are at the top of "Rules for the look". Where an entry below says "...", the Layout entry above still
holds and this adds to it.

### Renderer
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
- `scripts/settings.gd` - ... the LIGHTING row (HIGH / LOW, `Game.lighting_high`), second to last, before DISPLAY.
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
  per-pixel lights in their own colour, and the mirrored-light streaks as before. Interiors add (18 Dec 2026) light through up to four windows
  (`window_pass`, globals gr_wc/wu/wd/wk 0-3, set by homes.gd: housing.md) and a steeper lamp falloff (`falloff`). Roofed ground (`dry_mask` red below
  `dry_below`, green from there to `dry_below2`) keeps SHELTER_DAMP (0.4) of the wetness and no puddles.
  Puddles (3 Dec 2026; the user: the puddle pattern "repeats the same literally everywhere": it was painted into
  the road tile) come only from `puddle_at` (world space: a warped three-octave noise, and a slow `cover` field so some
  stretches stand in water and others are only damp); textures_hd.gd `road` and `wet_road` paint no pools now.
  4 Dec 2026 (the user: puddles still looked the same on every road square): `road` and `wet_road` lost their
  faint damp patches too; `puddle_at` now has dry stretches (`cover` about 40 m: roughly a third of 20 m squares
  bone dry), a `style` field blending broad sheets with clusters of small pools, and potholes (one POT_CELL 7 m
  cell in POT_SHARE 5 holds a round-ish pool kept wholly inside its cell, so no cell edge shows). Ground materials
  (those with `wet`, facing up) blend in a quarter-turned copy of their texture by a world-space field
  (`turn_mix`, about 8 m patches; the normal map follows in its own frame) so the 4 m road and paving tiles no
  longer show the same blotches side by side. One extra albedo sample (and one normal sample on HIGH) on ground.
- Window lights over time (1 Dec 2026, the user): ps1_body.gdshaderinc `window_on` turns each room (5 m of face, one
  2.5 m storey, by world position) of a building face's lit windows on or off for 5-20 minutes at a time (WINDOW_MIN,
  WINDOW_SPAN), WINDOW_OFF (0.3) of them dark at any moment, each switch eased over half a second; an off room's window
  pixels are dark glass. Only on materials with `windows` = 1, which lighting.gd sets on every facade texture but the
  screen wall (`_window_tex`). It can only darken windows the textures paint lit (the mean drops a little).
  `LOWLIGHT_WINDOWS=off` keeps them steady; `LOWLIGHT_WINDOW_SHIFT=seconds` moves their clock (pictures).
- `shaders/post.gdshader` - ... then the colour grade (`grade`, 1 = on): saturation compressed on dull surfaces
  (`grade_sat` 0.72; bright saturated light keeps its own), a toe that lifts the deep shadows (`grade_lift`) paid for
  by slightly lower mids (`grade_pull`) so the mean does not rise, a soft shoulder above 0.8, teal into the shadows and
  sodium warmth into the highlights (`grade_shadow`, `grade_high`). Rain, flash and vignette come after it.
- `scripts/vfx.gd` - ... wet streets: the ground's materials (lighting.gd `ground_textures`) get `wet` and the dry mask:
  one RGBA texture over the Crown and a 500 m square round Kiln Stack, DRY_CELL 2 m a texel: red where a deck roofs
  the ground (the Crown's tiles, exact; Kiln's Midline, sampled from the districts' `sheltered`), green where the
  Skyline roofs the Midline.

### Palette: what each painter is now
- textures_hd.gd
  - `grade(img, sat, val, warm, lit_sat)`: in place; caps opaque saturation keeping lightness, scales value, warms
    (red up, blue down). Self-lit texels untouched unless `lit_sat` < 1. `graded(tex, [sat, val, warm])`.
  - `GRADE`: road, paving, grate, manhole, brick, tenement, neon_frames graded as `cached` stores them.
  - `gritted(tex, profile)`: an old texture graded at its own size, scaled up (wrapped 3 x 3, cubic) to 512, alpha
    re-cut at 0.5 (lit pixels stay where they were), then worn per `GRIT`. Wear RNG seeded from profile and source
    pixels; three shared smooth-noise fields made once a run. Cached as user://texcache/grit_*.
  - `lightbox(variant)`: world.sign_tex (wide shop signs): uneven diffuser with tube bands, an invented alphabet
    (`_alphabet`, strokes on a 3 x 4 grid), a main line plus small script lines, dark steel frame, rain runs, specks,
    grime; 45% are lit faces with dark script. `blade(variant)`: the same for tall blade signs (stalls' vsign).
  - `container(paint)`: a shipping-container side (island/Saltflats/Kiln "box0..3"): rails, corrugations lit left,
    sun-bleached top, rust along the bottom rail and running down, scrapes, dents, a stencilled block of script.
  - `lawn()`, `foliage()`: Skyline beds and tree crowns, dark muted greens, soil and dead patches, lit tops.
  - road and paving: neutral warm-grey bases (no violet). neon_frames: one frame in four keeps a live tube, the rest
    are dead grey sleeves; tenement lit windows tungsten and tube white (no pink or mint).
- facades_hd.gd: `FGRADE` on every face but the screen wall; corporate keeps one strip of its two, dimmer.
- facades.gd: base colours muted (no violet or blue-green walls).
- textures.gd: `shopfront` (the ward's shops, detail.gd) -> `Hd.ward_shop` (1 Dec 2026: lightbox signboard with invented
  script, lit shelves of goods, reflections, steel door, kick plate; detail.gd skips the old grit pass for it),
  `sign` -> `Hd.lightbox`, `vsign` -> `Hd.blade`, `shutter` and `wall` -> `Hd.gritted` (metal, wall);
  `lantern` no longer draws the face-like ink mark (into scratch, so the numbers are drawn as before).
- stalls.gd: every kit material muted and gritted (walls wall, tarps/noren/banners/cloth cloth, crates wood/plastic,
  kiosks/counter/paints paint, ac metal, floor/mats ground, lanterns/shelves lamp, leaf leaf). `stall_paint0` (the
  gate's posts) is a dark oxide red, so the market gate reads as a rusted welded frame, not a red torii.
- island.gd: roof, concrete, metal, rust, crane gritted and muted; "box0..3" are `Hd.container`; new
  "road_stripe<n>" (own RNG, seed 30112026).
- detail.gd (ward): materials muted and gritted; shop glass tungsten/tube; awnings faded.
- roads.gd: barrier-top and edge lines and the bridge towers' strips use "road_stripe<n>"; tower lights white.
- kiln_decks.gd: no violet in the under-deck tint, grey steel, smoky glass (emission 0.03, was 0.12), "kd_teal" is a
  cold white, lawn/foliage, deck-edge line is a stripe; Midline lamps sodium/tube (no pink).
- kiln_deck_build.gd: rooftop slabs and blade signs are "sign<n>" / "stall_vsign<n>" lightboxes, not bare neon.
- kiln_ground.gd: the market's and wells' pink/violet lights are red and amber.
- kiln_sky.gd: `tree` = tapering trunk, two limbs, four hashed clumps (`_clump`, 42 triangles each); ~200 triangles.
- flats_props.gd: chimney bands on painted concrete in oxide red / dirty white.
- groundfloor.gd: the atlases graded (opaque 0.3, lit 0.42); cache stamp includes textures_hd.gd.

### Neon clean-up
Colour and material changes only, plus one width (the accent fins); no random numbers moved. Layout dump vs 93a746b
(prim lines ignored): every changed line is a batch at the origin; vertices 4,873,978 both (origin 4,180,233 both);
batches split by the new keys. Prims differ only by moving things (searchlight beams, 0.01 settles).

- island.gd: new keys, own RNG (seed 30112027): `tube_dead` (grimy grey sleeve, not lit), `tube_white` (dim cold
  fluorescent), `neon_dim<n>` (accent at about a third of the old glow). `_cell_hash(cell)` for choices that must not
  draw. Core towers: one in three (by cell hash) is an accent tower: tier bands and slab roof bands `neon_dim<n>`,
  fins `neon_dim<n>` and narrower (0.16 m; the `_mark` keeps 0.3); the rest: bands `tube_white`, fins `tube_dead`.
  The Spire: tier bands `neon_dim0`, corner strips dead. Harbour Tower's 58 m corner strips dead. Block kerb lines
  `road_stripe<n>` (core 1, mid 2, dock 4). City seawall: top line `road_stripe1`; of the three dots per cell edge the
  middle is a small `lamp`, the others `metal`. Roof-edge neon lines (14% of roofs) `neon_dim<n>`.
- avenues.gd: KERB and the grid kerbs `road_stripe<n>`; the boulevard's median top and crossing line "marking"
  (pale paint); the roundabout island's ring `road_stripe0`, its plinth line `road_stripe1`; the landmark column's
  48 m corner strips `tube_white`, its halos `neon_dim0/1`.
- upper.gd: Crown railing tops `road_stripe1`; plaza podium fascia tubes are warm "lamp" strips; the landing square's
  outlines `road_stripe1/0` (its eight markers stay lit).
- saltflats.gd, kiln.gd: seawall lamp-dots every 9 m kept as boxes, but only one in three (k % 9) is a small sodium
  `lamp`; the rest are dark `metal` fittings.
- kiln_ground.gd: in the Sump, fascia signs, their tubes and lights, and blade signs map the drawn colour onto the
  district accent by a hash of the face point (`_accent`: amber 5, red 4, white 1 in 10; `_accent_key` makes
  "kn_<base><i>_<accent>" from the drawn index's texture). Same numbers drawn. Outer streets unchanged.
- world.gd (ward): `WARD_WALL` tint (warm grey) on the tower materials; signs use `WARD_NEON` (magenta, teal, warm
  white, by the same pick); the discarded Tex.wall colours muted.
- textures_hd.gd neon_frames: the "lit frames round every window" on boulevard buildings were this face: the tile
  repeats every 5 m, so the live frame came back on every other window up a building. Now the live tube is lit only
  along its lintel (glow painted only there) and dead sleeves sit near the wall's tone. (Its own RNG draws a little
  differently: private to the texture.)

Detail pass (2 Dec 2026, city-plan branch): the "magenta pole" and the strong green fin were the accent towers' corner fins
(`neon_dim<n>`, lit from the street up): they are lit from FIN_FROM (18 m) up, a dead sleeve below (marks unchanged). The
screen walls' green wash was their light, a random NEON at 1.6: now `_screen_glow` (the accent 60% toward cold white,
1.1; the Spire's base lights too). Harbour Tower's amber band is `tube_white`, the penthouse rim `neon_dim0`, the Spire's
landing-deck edges `road_stripe2`, dock pier heads a bollard with a small `neon_dim4` light, the market sign towers'
lit cap a steel cap. kiln_deck_build.gd `accent`: Midline (and Skyline lobby) signs, blades and shop tubes show cyan
or cold white by a hash (`kd_<base><tone>_<cyan|white>`, the drawn tone's texture), lights to match. Stall kit shapes:
cart wheels and the gas bottle turned, potted plants a turned pot and leaf lumps, benches slatted with a back.
`stall_goods<n>` (market piles) repainted at 512 (textures_hd.gd `goods`).

Detail round 2 (2 Dec 2026, city-2 branch): the billboards are LED walls (island.gd `_screen`; textures_hd.gd `led_wall`
(variant, state, square): one invented ad over the face in `LED_TONES` (muted amber, steel blue, dull red, grey teal, a
white face, faded magenta), product shapes, headline and small print in invented script, price box, ticker, 64 px
cabinets with seams and uneven gain, dead cabinets and columns, a dark steel frame and catwalk). By a hash of the cell 4 in
10 are lit, 3 half-failed (a dead band, a torn row, dimmer), 3 dark (louvred dead cabinets, two pulled out); keys
`screen_l<v>` / `screen_h<v>` / `screen_d<v>` / `screen_sq0..1` (the Spire's two), framed in `screen_frame`; a lit one throws
its tone nearly white (half-failed at 0.45, dark none). The old "Screen wall" facade is still painted (its draws) but
nothing draws with `screens`. lighting.gd FLAT_PREFIXES has `screen_`. Accent tower fins are lit only over their top
third (`maxf(FIN_FROM, h / 3)`). The Heights' ground (rock, scrub, shore, gravel), hazard stripes and the channel floor
are textures_hd.gd `terrain(kind)` at 512 (textures.gd hands over; avenues' park and the Downs' gravel share them);
`marking`, street_kit's wire and tyre, parked cars' tyres, the Saltflats' and Kiln's amber/steel/bollard/dark/rock and
Kiln's deck amber and stain go through `Hd.gritted`. Remaining neon: upper.gd lift-booth caps and pad markers and the
Heights' pad ring are `tube_white` (lights cold white), the Heights' lookout rail `road_stripe0`, its village canopy edge
`tube_white`, the channel markers `neon_dim4`. Planning (audit2): ward towers capped at world.gd PENCIL (8 x narrow
side); Kiln Sump AC units never run into each other, roof slabs of neighbours lifted by a hash; Midline blade faces stand
proud of their frames. homes.gd `_in_container` keeps a home's door off island.gd `containers` (every dock container
built, AABB; `_discard` trims it).

### Not done yet
- Alpha cut-out trees: the cut-out material exists (world.gd `alpha_cut`, ps1_cut.gdshader, above), but the trees are
  still clumps; crowns could now be crossed cards.
- Still neon on purpose: the ward's signs (`WARD_NEON`, its accent), kiln.gd / saltflats.gd seawall dots (one in three a
  small sodium lamp since the neon clean-up; the rest dark fittings).
