---
paths:
  - "scripts/computer.gd"
  - "scripts/phone.gd"
  - "scripts/tips.gd"
  - "scripts/poker.gd"
---
# The computer, the phone, tips and poker

Moved from CLAUDE.md on 16 Dec 2026 (word for word, then corrected that day where it contradicted the code).
Claude Code loads this file when Claude reads or edits a file under `paths` above; the index in CLAUDE.md says
what is where.

- `scripts/computer.gd` - the home computer, a cyberdeck console (STATUS with the lease,
  JOBS with three courier contracts, the combat contract and the pest-control contract (five rows), POKER, and HOMES, which hands over to the housing board) drawn with `_draw` and driven by keys forwarded from main.gd. Its palette,
  chamfered panels, brackets and meters follow the user's "Exosuit Command Deck" artifact;
  keep new modules in that style. Fonts are in `fonts/` (Chakra Petch, IBM Plex Mono, OFL).
- `scripts/phone.gd` - the phone (Tab / D-pad up / Back, on foot or in a vehicle, even mid-air; time stops while it is up, so the vehicle waits and its engine idles): a handset drawn with `_draw` in the computer's
  palette that slides up from the bottom-right; home screen of app tiles: GARAGE
  (lists `world.cars`, SUMMON calls `world.summon_vehicle`), MAP, HOMES (opens the housing board), ARMS, TIPS (tips.gd's log),
  SETTINGS (settings.gd's rows, then QUIT TO TITLE through `to_title`) and CHEATS work;
  MESSAGES (`_draw_mail`): Game.social["texts"] newest first, read once selected (tip "messages" while one is unread).
  JOBS (`_draw_jobs`, `_job_use`): three courier offers priced from where he stands (world.gd `phone_offers` /
  `accept_local`, rebuilt after LOCAL_STALE m), then the combat and pest contracts, so work does not need the penthouse
  computer. BANK (`_draw_bank`, `BANK_ROWS`): wallet and bank balances, deposit / withdraw with the fee,
  pay debt from the bank, and STANDING (reputation words per side from `Game.social`, Cast.rep_word). In a vehicle GARAGE's SUMMON says GET OUT FIRST, the housing board's visit (Enter) says PARK FIRST,
  and WARP TO WAYPOINT moves the vehicle with him, stopped; the `phone_ride` tip teaches it. Pauses the game while up; keys are
  forwarded from main.gd. Add new apps to `APPS` and give each a `_draw_` screen.
  The ARMS app lists foot.gd's `GUNS` (buy with `Game.buy_gun`, choose with `Game.hold_gun`) and has the PRACTICE DRONES row;
  CHEATS has ALL GUNS. The handset itself is
  `_draw_shell` (shadow, side keys, brushed titanium frame, bezel, wallpaper) under the app and `_draw_glass_top`
  over it (rounded glass corners masked, camera capsule, home bar, glare); apps draw inside `SCREEN` and keep
  clear of its top 30 units (status bar) and bottom 42 (`_hints` and the home bar).
  The MAP app draws the island top-down (districts, expressway and ramp feet from `roads.routes`, landmarks,
  drops, vehicles, the player) and sets a waypoint (`phone.waypoint_hint`, shown on the HUD), cleared on
  arrival by `_check_arrival` (15 m on foot, 20 m in a vehicle, level distance).
  everything is kept in world metres and drawn through `_to_map` with the window `_view`
  (clipped to the map: `_map_line`, `_clip`, `Geometry2D.intersect_polygons`). The window is the old home window
  while the player and the chosen place are in it; otherwise it widens (eased) to hold both, and the whole of any
  district (`map_bounds`) either stands in. Districts add `map_shapes` (polygons, lines, labels) and `map_marks`
  (destinations: FLATS STRAIGHT, PERIMETER LOOP, KNOT SUMP, EAST QUAY; KILN LOOP, KILN SUMP, KILN NIGHT MARKET,
  KILN EAST QUAY; Kiln's decks add their own). The destination list scrolls with the
  focus. The scale bar switches to 500 m when 100 m is under 24 pixels.
  The CHEATS app is the test kit (`CHEATS` table, `_cheat`): credits, debt, food and energy, deliveries, UNLOCK ALL
  JOBS (every combat tier and pest site), WARP TO WAYPOINT (`_warp`, to the MAP's waypoint, at `_clear_spot`: the
  nearest place round it with a floor and room for him, so never on a drop box; at the controls the vehicle goes too), the saved switches in `Game.cheats` (`ammo` read in
  weapons.gd `fire`, `boost` in flight.gd `_boost`, `armour` in combat.gd `_player_hit` / `_crash`, `needs` in
  game.gd `_process`) and PRACTICE TARGETS (`combat.queue`: machines appear ahead once the player flies above
  `QUEUE_ALT`). Add a cheat: a row in `CHEATS` and a branch in `_cheat`; a switch also needs a `CHEAT_DEFAULTS` entry.
- `scripts/tips.gd` - tutorial tips: a card that slides in (bottom-left on foot, bottom-right in a vehicle) the first
  time the player is in a position to use something, says what it is for and shows its controls as glyphs (keycaps,
  pad buttons, and on a pad a small controller map with the taught buttons lit). `TIPS` is the table (id, tag, title,
  body, `rows` of [[control specs], label], `done` actions, optional `after` and `delay`); `_wanted` lists the
  situations (focus, on foot, driving, airborne, JET, combat, parcel, hunger, phone) most pressing first. A tip is
  learned when one of its `done` controls is used while it is up or after READ_TIME on screen (`Game.tips`, saved;
  `Game.tips_on` switches new ones off). One card at a time, GAP seconds apart. The phone's TIPS app lists them,
  replays a learned one (`replay`), switches tips off and resets them. Made last in main.gd's `_ready` (`main.tips`).
- `scripts/poker.gd` - five-card draw (Jacks or Better) rules and hand scoring.
