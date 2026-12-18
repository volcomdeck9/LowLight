---
paths:
  - "scripts/car.gd"
  - "scripts/boat_drive.gd"
  - "scripts/boats.gd"
  - "scripts/traffic.gd"
---
# Performance

Moved from CLAUDE.md on 16 Dec 2026 (word for word, then corrected that day where it contradicted the code).
Claude Code loads this file when Claude reads or edits a file under `paths` above; the index in CLAUDE.md says
what is where.

## Performance (4 Dec 2026)
Per-frame savings that change nothing on screen near the player: car.gd rests a ground vehicle nobody drives once it
has sat still on the floor for REST_TICKS (its physics tick is skipped until it is driven, given `vel` or moved; a
summon or warp moves it, so it settles again); boat_drive.gd ticks a boat tied up at its berth more than FAR_TICK from
the camera every FAR_STEP ticks (scaled delta) and skips its relight and spray there (relit once first); boats.gd relights
a boat only within RELIGHT_RANGE of the eye (once always). Measured headless at Crown Avenue, per frame: parked cars
0.63 -> 0.31 ms, moored boats 0.54 -> 0.05, scenery boats 0.45 -> 0.13. Biggest left: traffic.gd (~1.2-1.4 ms; drawing
far vehicles on alternate frames was tried and saved nothing downtown). Profilers outside the repo: /home/claude/perf
(prof2.gd times each script's per-frame work directly; rest.gd: parked cars rest, a summon wakes and settles one, it drives).

## Measured 17 Dec 2026 (cloud container, no GPU: script side and draw counts only)
Headless at the boulevard (`LOWLIGHT_CAM="60,1.7,-99,0"`, crowds on), the whole frame without drawing is 4.2 ms median
(p95 5.4). Switching each script's processing off for 60 frames between two runs of 60 with it on (profiler
/home/claude/perf/split.gd; about +-0.3 ms of noise per line): traffic.gd 1.4 ms, car.gd (19 nodes) 1.0, foot_hud.gd
0.8 (a queue_redraw every frame, nothing drawn), island.gd 0.56, boats.gd 0.53, foot.gd 0.38, fishing_ui.gd 0.35 while
not fishing, game.gd 0.29, sfx.gd 0.27; the rest under 0.25 each. Draws in one frame of the 3D view (opengl3 under
xvfb, /home/claude/perf/draws.gd): boulevard 2320 draw calls (850k triangles), the Crown 3488 (1.33M), the highrise
flat 269 (246k). Nothing was cut on these numbers: the draw calls are the likely cost on a real GPU, and need the
frame times from a real machine first.

## Benchmark (18 Dec 2026)
CHEATS: RUN BENCHMARK (bench.gd, made by phone.gd's "bench" row; on foot and outdoors) stands the player at five
fixed places (boulevard, Crown deck, Spire streets, the Flats Straight, a free camera 420 m over the city), settles
2.5 s, then times 5 s with V-Sync off and no frame cap: average, p95, p99 and worst frame, the 3D view's GPU and render
CPU time, and the most draw calls and triangles seen. Shown on screen 45 s, printed, and appended to
user://benchmark.txt with the build id, the graphics adapter, the lighting setting and the view size; V-Sync, the frame
cap, tips and the player's spot are put back. Here (no GPU, llvmpipe) it only proves it runs; numbers from a real machine
decide what to cut. Probe: /home/claude/perf/benchprobe.gd (headless or xvfb).
Census of what is drawn (/home/claude/perf/census.gd, headless, frustum-tested): looking north down the boulevard,
1424 of 2122 instances in view are Kiln's (kiln.gd 963, kiln_decks.gd 461), 300 to 600 m away, 684 of them under
100 triangles; each is one draw with its own material (per batch, key, tier and zone, for the batch's nearest lights),
so merging them is not pixel-identical and was not done unasked.

## Kiln far copies (18 Dec 2026)
kiln.gd and kiln_decks.gd build, for their middle tier (MID / MIDT: signs, shutters, stall dressing, lamps), one far mesh
per material, zone (decks: level) and MERGE x MERGE group of areas, lit by the lights nearest the group's centre
(`reach` widened to match), shown from SWAP (320 m from the group's centre) to the tier's own range; the per-area meshes
are its children through `visibility_parent`, so exactly one of the two shows. Draw calls (opengl3 under xvfb,
/home/claude/perf/draws.gd): boulevard 2311 -> 1954, the Crown 3589 -> 3378. Pictures from the boulevard, 320 m out
over the Kiln and inside on the Midline (/home/claude/perf/kd/shots.sh) differ from the old build only where two runs
of the old build differ from each other (rain, steam). MERGE 3 or a SWAP of 400 to 420 saved fewer draws from the
boulevard (more groups stay near). What is left: Kiln's FAR tier (about 370 draws in that view) and the many material
keys (one draw each per area); an atlas would cut those, a larger change.
