---
paths:
  - "scripts/fishing.gd"
  - "scripts/fish_data.gd"
  - "scripts/fish_mesh.gd"
  - "scripts/fishing_ui.gd"
  - "scripts/tackle.gd"
---
# Fishing

Moved from CLAUDE.md on 16 Dec 2026 (word for word, then corrected that day where it contradicted the code).
Claude Code loads this file when Claude reads or edits a file under `paths` above; the index in CLAUDE.md says
what is where.

- Fishing (30 Nov 2026, built on a branch, now in main; the user asked for fishing in the spirit of Nivalis, all of it invented):
  - `scripts/fishing.gd` - `world.fishing`: the mode. On foot, rod owned, at open water's edge (`world.terrain_at` NAN
    ahead; the Heights reservoir is fresh water), "use" starts it. States ready -> charge (hold `fish_reel`) -> flight
    (the float's arc) -> wait (nibbles, then a bite; rumble) -> bite (strike window, wider with a better rod) -> fight ->
    card. The fight: `tension` (hold reel to raise it, fish surges by behaviour steady/darting/diving/thrashing, lean the
    left stick against the run), snap over max for a moment, slack throws the hook, `progress` full lands it. Water height
    in one place (`_water_y`: `island.sea.height_at` when the sea has it, else SEA_Y). Habitat from the cast point
    (harbour, open, sump, fresh), night/dusk/day and rain bias the pick; HOTSPOTS (fixed list, a few lit per night by a hash
    of the day) raise rare odds. Own RNG (`LOWLIGHT_FISH_SEED`). Gestures fishing_idle / fishing_cast / fishing_reel are
    played if hero.scn has them (not yet: the user will download Mixamo clips), else a still pose.
  - `scripts/fish_data.gd` - `SPECIES` (24, four habitats, one legend each) and `JUNK`; the journal, kiosk, card and mesh
    all follow from it. `scripts/fish_mesh.gd` - a low-poly fish per species (lofted profile, flat fins, 256 x 128 skin),
    cached; `outline(id)` for 2D. `scripts/fishing_ui.gd` - the fight gauge, the catch card (fish on a small stage) and
    the kiosk menu (RODS, BAIT, SELL). `scripts/tackle.gd` - the tackle kiosks (five, waterfront sites, first clear spot by
    an overlap test, no RNG draws); tip "tackle".
  - State `Game.fishing` (rod tiers 1-3, bait, cooler of 10, journal, totals; old saves load defaults). Actions
    `fish_reel` (RT / A, Space / LMB) and `fish_quit` (B, Esc). Phone: FISH app (JOURNAL, COOLER: eat one), CHEATS GIVE
    ROD + BAIT, INSTANT BITE (`bite`), FILL FISH JOURNAL. Tips: fishing, strike, fight, tackle, journal.
  - Test hooks: `LOWLIGHT_FISH=1` (on the west dock quay, rod ready), `=wait`, `=bite`, `=fight`, `=card`, `=menu`,
    `=kiosk`; `LOWLIGHT_FISH_ID=<species>`. Bot fights: /home/claude/fishtests/fights.gd (BOT=good|none|hold, IDS, RUNS,
    ROD; headless `--fixed-fps 60 -s`), saveload.gd (STEP=write|read|old), lineup.gd (fish meshes), shot.sh.
  - Not done: noodle counters do not buy fish; no fishing animations yet.
