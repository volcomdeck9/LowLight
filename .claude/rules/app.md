---
paths:
  - "project.godot"
  - "export_presets.cfg"
  - "scenes/main.tscn"
  - "scripts/main.gd"
  - "scripts/title.gd"
  - "scripts/settings.gd"
  - "scripts/game.gd"
  - "scripts/music.gd"
  - "scripts/sfx.gd"
  - "scripts/feel.gd"
  - "scripts/storm.gd"
---
# The app shell: project settings, main, title, settings, the Game autoload

Moved from CLAUDE.md on 16 Dec 2026 (word for word, then corrected that day where it contradicted the code).
Claude Code loads this file when Claude reads or edits a file under `paths` above; the index in CLAUDE.md says
what is where.

- `project.godot` - window is 1280x960 to start, resizable, stretch aspect "expand": the canvas is never smaller than 1280x960 and widens
  (or deepens) to the screen's shape, so every menu laid out for 1280x960 fits and centres. The 3D view renders at the window's own
  pixels, at most `MAX_VIEW_H` (1440) tall, with 4x MSAA, and follows every resize (main.gd `_fit_view`). DISPLAY in the settings
  (`Game.fullscreen`, saved, default full screen; main.gd `apply_display`, skipped headless, for pictures and on the Deck).
- `scenes/main.tscn` - one Control node. Everything else is built in code.
- `scripts/main.gd` - SubViewport setup, HUD, input routing, debug hooks. `_pad_key` is the one place a pad button becomes the
  key a menu (computer, phone) expects; `Game.using_pad` follows the last device used (`_note_device`).
- `scripts/title.gd` - the title screen over the live city at start (skipped under LOWLIGHT_SHOT or headless unless
  LOWLIGHT_TITLE=1): CONTINUE, NEW GAME (asks twice; `Game.reset_game`, save, reload the scene, `skip_once` skips the
  title once; settings, cheats and learned tips are kept), SETTINGS, QUIT. Pauses the game; main.gd forwards keys (pads as keys, Start = Enter).
- `scripts/settings.gd` - the settings rows (music switch, music, master, effects and rain-and-city volumes, invert Y, JET assist,
  LIGHTING, DISPLAY) shared by the
  title screen and the phone; add a setting here and both show it. Each change saves.
- `scripts/music.gd` - the music player: the user's tracks in `audio/music/<mood>/`, chosen by place (see Sound).
- `scripts/sfx.gd` - sound effects (main.gd's child Sfx): menus, footsteps, guns, hits, blasts, the player's engine (see Sound).
- `scripts/feel.gd` - (17 Dec 2026, the polish pass) game feel (main.gd's child Feel): camera shake and pad rumble. It
  listens like sfx.gd: car.gd's `bumped` (m/s lost in one tick past BUMP_SIGNAL 2.5, at most one per BUMP_GAP) and
  `landed` (m/s into the ground) on the vehicle he drives, plays their sounds ("car_bump", "car_crash", "car_land"),
  holds a light rumble through a slide and on open ground, keeps a faint tremble near top speed, and feels his own
  guns (weapons.gd `fired`, team 0), blasts near the camera (`exploded`) and any drop in Game.health. Shake is trauma
  applied as the current camera's h_offset / v_offset (no camera script changes; LOWLIGHT_SHOT pictures never shift).
  `kick(trauma, weak, strong, time)` from anywhere. Settings CONTROLLER RUMBLE (`Game.rumble_on`) and CAMERA SHAKE
  (`Game.shake_on`), both saved. The ground and hover chase camera widens with speed (car.gd CHASE_FOV 65 + CHASE_FOV_RUSH
  11 x speed squared, as flight.gd does in JET). The SETTINGS lists (phone and title) scroll, SET_ROWS 9 at once.
- `scripts/storm.gd` - (17 Dec 2026) main.gd's child Storm: when lightning strikes and how far off. Sets `bolt_age` and
  `bolt_at` on main.gd's `sky_material` and `post_material` and emits `struck(distance)`, which sfx.gd's `thunder`
  hears. `strike(distance)` for tests. No strikes with LOWLIGHT_SHOT.
- `scripts/game.gd` - autoload `Game`: clock (a day is about 24 real minutes, `MINUTES_PER_SECOND` 1; no 02:00 cutoff:
  an empty energy bar for EXHAUST_GRACE game minutes passes you out), credits (the wallet: lost on a reprint) and `bank`
  (safe; `deposit` / `withdraw` with the phone's BANK_FEE, `pay_bill` takes wallet then bank: rent and debt), `health`
  (the body on foot: player.gd falls past HARD_FALL hurt it, LETHAL_FALL 22 m/s kills; `hurt`, heals HEAL_RATE) and the
  REPRINT (`reprint(cause)`: wallet and cargo lost, jobs fail, REPRINT_FEE, signal `reprinted`; main.gd `_on_reprinted`
  fades in at story spot "reprint_wake", the penthouse if no clinic is built; CHEATS: UNKILLABLE ON FOOT, DIE), `base`
  (the slum start: NEW GAME sets "squat": you wake at story spot "squat_bed", no rent; the Harbour Tower doors offer
  the lease for LEASE_DEPOSIT, `sign_lease` -> "penthouse". With no save at all, and for old saves, it is "penthouse",
  so the test hooks still start upstairs; `LOWLIGHT_START=squat` tries the slum start), hunger, energy, rent, courier rank and
  fees, the express clock, the lease buy-out (the goal), save file, and the input table
  `BINDINGS` (key and pad inputs per action). `Game.prompt_key(action)` names the control for
  the device in use ("E" or "X"); use it for any text that mentions a key.
- 23 Dec 2026 (audit). Saves: `save_game` writes save.json.tmp, copies the old save to save.json.bak, then renames;
  `load_game` falls back to the .bak if save.json is damaged (that file is kept as save.json.bad). To clear a save delete
  save.json and .tmp. Closing the window saves. The carried parcel is saved ("parcel", with its drop point's name:
  names must stay unique; world.gd `_find_saved_drop`). `Game.begun`: false until NEW GAME (saves without the key count
  as begun); the title hides CONTINUE until then. Messages stack (main.gd `_show_toast`, TOAST_MAX 5): send each fact as
  its own `Game.message`. Eviction emits `Game.evicted` and main.gd rebuilds the scene as NEW GAME does. Passing out at
  the controls takes him home and sets the vehicle down by a street (main.gd `_on_slept`).
