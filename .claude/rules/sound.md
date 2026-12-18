---
paths:
  - "scripts/music.gd"
  - "scripts/sfx.gd"
  - "audio/**"
---
# Sound: music and effects

Moved from CLAUDE.md on 16 Dec 2026 (word for word, then corrected that day where it contradicted the code).
Claude Code loads this file when Claude reads or edits a file under `paths` above; the index in CLAUDE.md says
what is where.

## Sound
Music is in (`scripts/music.gd`, a child of main.gd named Music); sound effects are in `scripts/sfx.gd` (child Sfx).
- Tracks are the user's own files in `audio/music/<mood>/` (mp3 or ogg). Adding a file to a mood's folder is all
  it takes; a new folder is a new mood, but it only plays once `mood_for` returns its name.
- Moods, most important first: `combat` (combat.gd or strays.gd `live`), `home` (`world.indoors`), `drive` (in a
  vehicle; aircraft ask for `flight`, which falls back to `drive` via FALLBACK until that folder exists), `menu`
  (phone, computer or housing board up while on the street; indoors and in vehicles the place's music keeps
  playing), `street` (on foot outdoors, silent until a `street` folder exists).
- Several files in a mood shuffle (never the same twice running); one file replays. Mood changes wait SETTLE
  (1.5 s, combat at once) and crossfade (2.5 s, 0.8 s into combat); a mood re-entered within 90 s resumes its
  track where it was. Its own RNG, seeded from the clock: it draws nothing from world generation.
- Level: `Game.audio` master x music (0.8 x 0.5 by default, saved) on the "Music" bus, made in code, set on the
  SETTINGS screens. `Game.music_on` (saved, default on) silences it: `Game.toggle_music` from M or a held pad Back
  (main.gd `back_down`, BACK_HOLD 0.6 s; a shorter press is still the phone). The title screen always asks for `menu`. The tracks sit between -16.4 and -14.2 LUFS as supplied; they are not normalised.
- Test: /home/claude/mtests/menus.gd (LOWLIGHT_TITLE=1) drives the title, the phone's SETTINGS, M and held Back.
  /home/claude/mtests/music.gd prints mood, track, position and fades twice a second (MOVE_AT/BACK_AT
  teleport to the street and back, SEEK_END jumps near each track's end). Headless runs use the dummy audio
  driver, so this proves the logic, not what it sounds like.
Sound effects (sfx.gd):
- Files in `audio/sfx/<group>/` (ogg), Kenney's CC0 packs for now (`audio/sfx/SOURCES.md` says where each came from).
  `SOUNDS`: name -> [group, file stems (`name_*` = _000.._004), dB, pitch wander, bus]; a different file each time.
  `ENGINES`: the loop for the vehicle the player is in (ground, hover, jet), volume and pitch rising with speed;
  `ENGINE_VOICE` gives each ground kind its own pitch and level from the one car file (bike high, bus low).
- It mostly listens, so other scripts need no edits: it polls the screens (phone, computer, title, housing board, tips)
  for open/close sounds, hears menu keys in its own `_input` (it is main's child, so it sees them first), counts the
  player's walked distance for footsteps (concrete outside, wood in the penthouse, carpet in a bought home; a thud on
  hard landings), watches `world.foot` for draw/holster/reload, and hears weapons.gd's `fired` (every weapon, by its
  WEAPONS name), `round_stopped` (on a machine or the world) and `exploded`. Game.message plays a soft blip.
- One-offs from anywhere: `main.sfx.play(name)` (flat) or `main.sfx.play_at(name, position)` (in the 3D view; the
  pool of players lives under world, so it is heard from the view's camera).
- Levels: master x sfx on the "SFX" bus, master x ui on "UI". EFFECTS VOLUME is on the SETTINGS screens.
- Ambience (`AMBIENCE`, `_ambience`): rain and the city hum loop on the "Ambience" bus (master x ambience, RAIN AND CITY
  VOLUME on SETTINGS), mixed by place: open air, under the Crown's deck (`vfx.sheltered`: rain further off), indoors
  (`world.indoors`: rain on the glass, city faint, and since 17 Dec the "room" loop: air, mains hum, a fridge), in a vehicle (both lower, the city fading above 40 m). Mix in `amb_mix`.
- Sources other than Kenney: OpenGameArt CC0 (rain, city hum, car engine). The user's PC keeps the originals in
  `D:\Lowlight\Animations Lowlught\Sounds`; the built-in browser downloads straight into it.
- Car knocks and landings: feel.gd plays "car_bump" (Kenney impact_generic_light), "car_crash" (impact_metal) and
  "car_land" with its shake and rumble.
- Tyres (`_tyres`, 17 Dec 2026): the ground car he drives squeals with car.gd `slip` past SCREECH_FROM 9 degrees, full
  at SCREECH_FULL 35 and over SCREECH_PACE 15 m/s; SCREECH_GRIP 0.6 of that without the handbrake slide; never off road
  or in the air. `screech_amount` (0..1) for tests.
- Traffic (`_traffic`): TRAFFIC_VOICES 4 engine loops (the car file) on the traffic.gd vehicles nearest the camera,
  from `near_cars()` (the ones with collision boxes, within 60 m). A voice keeps its car while it stays among the
  nearest and fades in and out over TRAFFIC_FADE; pitch rises with speed, each car its own note, heavy ones lower and
  3 dB louder, and the pitch bends with how fast the car closes or pulls away (Doppler, by hand: the cameras have no
  doppler tracking on). `traffic_heard` for tests.
- Thunder (`thunder`, `_thunder_clock`): storm.gd's `struck(distance)` queues it distance / 343 s later on its own two
  players (Ambience bus): "thunder_near" (a crack, then the roll) under THUNDER_NEAR 1500 m, else "thunder_far", up to
  THUNDER_QUIET 14 dB down and lower in pitch at 4.5 km; 7 dB down indoors, 4 in a vehicle.
- Made here, not recorded: `vehicles/tyre_screech.ogg`, `ambience/thunder_*.ogg` and `ambience/room_hum.ogg` come from tools/make_sounds.py
  (shaped noise, fixed seeds; CC0). OpenGameArt was out of reach from the cloud computer. Swap in recordings any time.
- Missing: other cars' tyres, air traffic engines, sounds for things in a room (a kettle, a door, a screen).
  Test for the room loop: /home/claude/feeltests/room.gd (headless) puts him in the penthouse and out; ROOM TEST: OK.
- Test: /home/claude/feeltests/sound2.gd (LOWLIGHT_DRIVE=1 LOWLIGHT_NPCS=off LOWLIGHT_CAM="725,0,-280,0", headless,
  `--fixed-fps 60`) slides the car, strikes near and far lightning and parks by the traffic; prints SOUND TEST: OK.
- Test: /home/claude/stests/walk.gd (headless, `--fixed-fps 60 -s`) walks, runs, jumps and drives the phone, printing
  `sfx.played`. `LOWLIGHT_SFX_LOG=1` prints every sound with any other hook (LOWLIGHT_GUN, LOWLIGHT_FIGHT,
  LOWLIGHT_DRIVE). Headless uses the dummy audio driver: this proves what plays when, not how it sounds.
Nothing sampled or copied from a game, film or song unless the user supplies it.
