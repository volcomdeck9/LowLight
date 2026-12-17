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
