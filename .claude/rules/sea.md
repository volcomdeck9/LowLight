---
paths:
  - "scripts/sea.gd"
  - "shaders/sea.gdshader"
---
# The sea

Moved from CLAUDE.md on 16 Dec 2026 (word for word, then corrected that day where it contradicted the code).
Claude Code loads this file when Claude reads or edits a file under `paths` above; the index in CLAUDE.md says
what is where.

- `scripts/sea.gd` + `shaders/sea.gdshader` - the sea (30 Nov 2026; in main since 1 Dec): built by island.gd `_sea()`
  and kept as `world.island.sea` (the old scrolling texture is still painted and dropped for its RNG draws; the
  collision box under the surface is unchanged). One camera-following grid (about 23,000 triangles, 2/4/8 m cells out
  to 200 m, flat beyond; snapped to 8 m so no vertex swims). Four sine waves (`WAVES` in sea.gd = `WAVE_*` in the
  shader: change both) on the script's own clock (`time` -> `sea_time`), calmed to a quarter against the land.
  Queries: `height_at(xz)`, `normal_at(xz)` (the drawn surface, now), `shore_dist(xz)` (metres to land, up to 32),
  `LEVEL`, `ripple(pos, strength)` (eight live rings, drawn only), `sheet(state)` (the same water for another level
  surface: the Heights' reservoir), `set_state` (swell height, 1 = normal). Baked maps over the 2304 m square (2048 until piece 3) at
  `MAP_ORIGIN`: the shore map (1024 px; land = `world.terrain_at` or a StaticBody3D under 2.6 m, so piers, pylons
  and the causeway count, AnimatableBody3D boats do not; baked three physics ticks after the world is built, about 2 to 5 s, then kept in
  user://texcache/sea/ until one of `STAMP_FILES` changes) and the light map (512 px, every light in the island pool
  and the ward's list, plus one warm glow per building noted by groundfloor.gd, by height, standing in for its lit
  windows; rebuilt each run in milliseconds). The shader: fresnel between black water and the sky's
  horizon, the light map smeared along the sight line into reflections (6 samples on LIGHTING LOW, 10 on HIGH, plus
  sharp streaks from the six per-pixel lights on HIGH), six short wind ripples (plain sines bent and gusted by one soft
  noise: a normal-map texture read as cracked paving, do not bring one back), rain rings within 38 m, foam within about
  4 m of land, and the city's smog (same maths and `fog_color`, but thinned to 30% on the mirrored share so the far sea
  carries the horizon's glow and the sea meets the sky at a visible line). Since the 3 km ceiling (18 Dec) the light map is read through `light_at`, which fades the map's
  last 3% to black (a coarse mip seen from high up clamped its border into bright bands across the sea), and the fog
  reaches full from 3.8 to 6.6 km whatever the height, so the mesh's 7 km edge never stands against the sky. The sea may be brighter than the old flat one. A district added outside the map's square
  needs `MAP_ORIGIN` / `MAP_SIZE` widened; new land anywhere needs its script in `STAMP_FILES` or the cached shore
  map goes stale. `LOWLIGHT_SEA_STATS=1` prints the bake times.
  1 Dec 2026 (boats-drive): each wave is Stokes-shaped, sin - sharp * cos(2x) (WAVES[4] = WAVE_SHARP: narrow crests,
  flat troughs, mean level unchanged), heights up a little (MAX_AMP 0.43); whitecaps on the sharp crests (`crest_foam`,
  gusted streaks, out to 150 m); `hull(key, pos, bow, half_len, half_beam, speed)` marks a hull for this frame and the
  shader (`hull_a` / `hull_b`, the 8 nearest the camera) foams its waterline and draws its wake (centre wash and the
  Kelvin V arms, longer with speed); `glitter` breaks the light columns into sharp glints near the eye.
  23 Dec 2026 (audit): as the island pool grew the light columns ran together and the harbour read as pale sand, from
  the air most of all. In the shader: `tame` takes the distance give-back off again past about 85 m and on steep views;
  `STREAK_FULL` (0.20) limits what many lamps add up to BEFORE the waves break it up, so a dense shore keeps its facets
  (sparse lamps are hardly touched). Raise STREAK_FULL for a brighter harbour, not `streak_gain`. The shore foam is torn
  by the noise and its lamp light is limited, so it is no longer a solid grey sheet by a lit quay.
