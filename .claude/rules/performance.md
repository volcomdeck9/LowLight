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
