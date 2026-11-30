# Palette pass (30 Nov 2026, branch grit-palette)

Grounded, adult, low-budget cyberpunk instead of candy colours. No geometry changed except the Skyline's trees;
no random numbers moved (layout dump proof in the commit message).

## Proposed CLAUDE.md "Rules for the look" lines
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

## What each painter is now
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
- textures.gd: `sign` -> `Hd.lightbox`, `vsign` -> `Hd.blade`, `shutter` and `wall` -> `Hd.gritted` (metal, wall);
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

## Not done / needs others
- Alpha cut-out trees: ps1.gdshader reads alpha as "self-lit". Needs e.g. `uniform float alpha_cut = 0.0;` (when > 0:
  discard where tex.a < alpha_cut and do not treat alpha as self-lit). Then crowns can be crossed cards.
- Outside this pass's files, still neon on big planes/edges: avenues.gd `KERB` and median (`neon1`, the boulevard's
  cyan kerb lines), upper.gd's Crown rail lines, kiln.gd / saltflats.gd seawall lamp dots, world.gd ward wall colours.
- Kiln Sump blade signs still pick any NEON colour (the pick draws RNG); a district accent remap is not done.

# Neon clean-up (30 Nov 2026, branch grit-neon)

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

Not done: the Crown's screen-wall billboards (screens texture, saturated purple/green) and a magenta pole beside them
on the deck (not island neon0; source not traced); the green accent fin still reads strongly at close range.
