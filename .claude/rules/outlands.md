---
paths:
  - "scripts/expansion/**"
---
# The world expansion: shared plan and registry

Moved from CLAUDE.md on 16 Dec 2026 (word for word, then corrected that day where it contradicted the code).
Claude Code loads this file when Claude reads or edits a file under `paths` above; the index in CLAUDE.md says
what is where.

- `scripts/expansion/` - the world expansion (30 Nov 2026, after the first playtest; the user chose new land over
  stretching the city's grid). `plan.gd` holds the shared numbers every piece reads: footprints of the new districts,
  highway widths (HW_WIDTH 25, 3+3 lanes), the stacked levels (SUMP 0, MIDLINE 14, SKYLINE 30: the lower a level, the
  poorer it is), CLEAR headroom 5.5 m, MAX_GRADE 0.10, AIRSPACE (3000 since 4 Dec 2026; island.gd keeps its own copy, change both), the Knot, and `PORTALS`
  (where a highway ramp foot meets a district street: position and heading). `outlands.gd` is the one registry world.gd
  talks to (`world.outlands`): `plan` / `build` / `light` in world.gd's `_ready` order, and `land_at`, `deck_at`,
  `covers`, `safe_at`, which world.gd's `terrain_at`, `ground_at` and `safe_ground` consult after the city and the
  Heights. A new district is a script listed in `outlands._make()` with that interface and its own RNG.
  Pieces: 1 (30 Nov) the 3+3 ring, east bridge, the Knot and the Saltflats; 2 Kiln Stack (three tiers) and the north
  spur on to it; 3 Southshore, the Downs, the arterial and the south spur; 4 wide avenues through downtown (`scripts/downtown.gd`, above).
