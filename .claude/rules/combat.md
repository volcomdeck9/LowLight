---
paths:
  - "scripts/weapons.gd"
  - "scripts/combat.gd"
  - "scripts/foot.gd"
  - "scripts/foot_hud.gd"
  - "scripts/strays.gd"
  - "scripts/stray.gd"
  - "scripts/enemies.gd"
  - "scripts/enemy.gd"
  - "scripts/enemy_pose.gd"
  - "scripts/bogey.gd"
  - "tools/bake_weapons.gd"
---
# Weapons and combat, in the air and on foot

Moved from CLAUDE.md on 16 Dec 2026 (word for word, then corrected that day where it contradicted the code).
Claude Code loads this file when Claude reads or edits a file under `paths` above; the index in CLAUDE.md says
what is where.

- `scripts/weapons.gd` - every weapon and projectile: the `WEAPONS` table (kinds gun, missile, decoy), mounts
  (`make_mount(owner, muzzle, loadout, team)`: any node can carry one; `fire`, `refill`, `incoming`), tracer
  rounds (one ray at firing says where they stop on the world), homing missiles with smoke trails, flares that
  steal missiles, sparks, explosions and falling wreckage. Pools: one MultiMesh each (rounds through
  `shaders/vfx_streak.gdshader`, lights through vfx_glow, smoke through vfx_puff, missiles and wreckage
  through `world.mat`), written as whole buffers once a tick. Hits come from combat.gd's `targets` list only.
- `scripts/combat.gd` - `world.combat`: the player's airframe per aircraft (hull saved in `Game.hulls` by name via `_note`, shield, mount; recipe `armour`,
  `weapons`, `muzzle`), target pick and cycle, missile lock, lead point and pad aim assist, damage, the disabled
  fall and tow (fee), rearm/repair on the home pad and upper.gd's pads, `ENCOUNTERS` (contracts: title, brief,
  where, groups of [kind, count], pay, unlock), the JOBS offer, spawning near the marker, win/flee/fail,
  `instant` (the test hook), the tower grid machines steer by (`tower_at`), HUD queries (`warnings`, `lead_point`).
- `scripts/foot.gd` - `world.foot`: guns carried on foot. `GUNS` (label, invented maker, price, mag, reload, two_hands, zoom) and
  `SHAPES` (each gun's boxes, now only the fallback, and its first-person `view`). Each gun is drawn from `models/weapons/<id>.res`:
  ten guns (ORDER: wren, maul, tithe, moth, cinder, brace, bellows, lantern, toll, needle) from Quaternius' Ultimate Gun Pack
  (CC0) and, for CINDER, Zsky's Low Poly Weapons Pack V.1 (CC BY 4.0: credit kept in CREDITS.md; any new CC BY asset adds a line there).
  FBX sources and licences in `models/weapons/src/` (not imported: .gdignore), baked by
  `tools/bake_weapons.gd` (`godot --headless --path . -s res://tools/bake_weapons.gd`) into foot.gd's frame (grip at the
  origin, barrel -Z), with `muzzle` / `fore` metas. The packs colour by material, so the tool repaints each material colour
  (`_restyle`: gunmetal and dark polymer) into a 16 px cell of one shared 256 px `colormap.res` and points the UVs at it.
  950-2,800 triangles each: over the ~100 prop guideline, accepted for held guns (one on screen); ballistics are under the same id in weapons.gd `WEAPONS`. One mount on
  the player (team 0, a magazine per gun; reserve ammo is unlimited). Draw/holster, next gun, aim, trigger (its own exact
  rate timer, `_cool`), reload, pad aim assist (`ASSIST_CONE`, `ASSIST_SHARE`), a small muzzle flash, the gun in the hand
  (third person) or in front of the camera (first person). Input is polled; `menu_up` (set by main.gd) and `swallow()` keep
  menu presses out. Guns do not come out indoors, in vehicles or seated. Owned and held guns are `Game.guns`.
  Under the arms the body plays a gun clip (`body()`: "pistol_" set for one-handed guns, "rifle_" for two-handed): idle,
  aim, fire (0.4 s after a shot), walk/run going forward (sideways and back keep the plain walk), reload (sped to
  the gun's reload time; the left arm is the clip's then), and draw/holster: `SHIFTS` picks the stretch of a clip
  where the hand travels and squeezes it into SHIFT_TIME (holstering a pistol plays the draw backwards); the arms
  are the clip's and the gun is hidden for that time. Test: /home/claude/atests/gun_body.gd.
  hero.gd poses the arms for it (`shoulder`, `reach`, a SkeletonModifier3D after the clip). First person with a gun out the
  body is drawn too (player.gd sets `hero.headless`: the Neck bone is shrunk to a point each frame, `_shrink`) and
  `_pose_first` brings his hands to the gun hung by `_view_transform` (models' `view`: pistols close, two-handed guns low
  and right with the stock off the edge; `VIEW_TURN` turns the barrel in so its side shows). Unarmed first person still
  draws no body; player.gd faces the camera's way,
  pulls the camera in and narrows the fov while aiming, and scales look speed by fov.
- `scripts/strays.gd` - `world.strays`: the street machines the guns are for, and the pest-control contract. `STRAYS` (gnat,
  magpie, ox: hp, radius, speeds), `PARTS` (meshes), `SITES` (title, brief, where, leash, groups, pay, unlock by
  `Game.pests_won`), `PRACTICE`. One offer at a time like combat.gd (`offer`, `make_offer`, `accept_offer`, beam, `hint`);
  machines come out within 70 m of the site; the last one down pays (`Game.win_pest`); it lapses overnight.
  Each contract machine shot down counts in `Game.pest_down` (saved), and `_release` leaves that many out, so a reload
  mid-fight does not bring the whole group back. Rounds from the guns on foot (mount `street`) hit only targets marked
  `street` (these), never an air-combat machine. `practice()`
  is the phone's PRACTICE DRONES row. Own RNG, at most 16 live. combat.gd lists `list` as team-1 targets.
- `scripts/stray.gd` - one street machine: harmless (no guns, no body), wanders in ray-tested hops inside a leash round its
  home, darts away when hit (`flinch`), neighbours scatter.
- On-foot combat (1 Dec 2026, first pass, merged). `scripts/enemies.gd` (`world.enemies`): armed enemies, street
  people as targets, the player as their target, gore, ground pursuit spawns. Every body is a weapons.gd target with
  "tall" (a capsule from the feet: `_strike` finds the nearest along the round, `hit_at` / `hit_dir`) and "flesh" (blood,
  no spark); head shots over HEAD_FROM x HEAD_MULT. Teams: player 0, enemies 1, street people 3 (anyone's rounds hurt
  them). Street people near the player (PEOPLE_RANGE) are listed; hit, they are taken off their crowd (`_seize`: out of
  "street_people"), flee (`panic`, also on any gunshot within PANIC_R) or fall; the dead are remembered by `person_seed`
  for the session (city_crowd.gd `_make` skips them). Crimes: Law PERSON_HIT_HEAT / PERSON_KILL_HEAT, a cop killed Law
  COP_KILL_HEAT, a Clinker Street GANGER_KILL_HEAT. The player takes ENEMY_DAMAGE of a round on foot (Game.hurt, cause
  "shot": the usual reprint, which clears every enemy), CAR_DAMAGE in a ground vehicle. Blood: weapons.gd puffs in dark
  red, cut-out quad decals (DECALS) on what is behind a hit and under it, a pool that spreads under a body; bodies tip
  over (FALL_TIME) and stay BODY_TIME (MAX_BODIES). Bodies: people.gd persons with the hero's rifle_/pistol_ clips
  scaled to them, on a fresh AnimationPlayer of their own (`swap_player`: adding clips to the body scene's shared library,
  or to a copy on a playing AnimationPlayer, crashed Godot 4.5).
  `scripts/enemy.gd`: one enemy (CharacterBody3D): `SIDES` law (slate vest, teal band, LANTERN/WREN/MAUL) and street
  (CLINKER, brown vest, amber band, MOTH/WREN/BELLOWS/MAUL/CINDER); `_pick_spot` scores spots round the player (in sight,
  cover within 1.6 m, flankers off his facing, apart from the others, reachable on the walk grid, scored by path length),
  "move" (follows `_path` corners, re-paths every REPATH s and when stuck) / "fight" with bursts, reaction time, aim error
  by range and his speed, reloads, a flinch and knock-back when hit, the gun dropped on death. At a cover spot he crouches
  and stands to shoot a burst (`_peek`; crouched he is a shorter target, `tall_now`).
  Fixes (fix-combat, 1 Dec 2026): enemies.gd's walk grid (`nav_path`, `nav_covers`): an AStarGrid2D NAV_N x NAV_N of
  NAV_CELL round the player from physics probes (floor near his level, nothing from 0.5 to 1.4 m over it), built over
  NAV_N / NAV_ROWS physics ticks while enemies are up, rebuilt past NAV_MOVE or NAV_AGE; paths string-pulled by rays.
  `scripts/enemy_pose.gd` (SkeletonModifier3D after the clip, on every enemy and on any body that falls): `crouch`
  (hips down, legs folded), `arms` (enemy.gd `_pose_arms`: the gun hung on the line of fire or at LOW_READY from the
  shoulder and the hands IK'd to grip and fore-end, as foot.gd does for the player), `dead` (limp: arms down by the
  sides, one knee out, head lolled) blended in while enemies.gd `_bodies` buckles and topples the node over FALL_TIME.
  `vest`: the torso's triangles (skin weights on the spine bones) pushed out 1.6 cm, skinned to the same skeleton, in a
  64 px cloth with a self-lit band. Blood puffs are clamped to PUFF_NEAR of their camera distance (`puff_size`).
  Hooks: `LOWLIGHT_ENEMY_CROUCH=1`, `LOWLIGHT_ENEMY_DEAD=1`. Test: /home/claude/ctests_fc/rough.gd (headless
  `--fixed-fps 60 -s`: cheat row, grid and paths, cover, vest, bodies lying with arms down, ground pursuit on foot and
  in a car arriving and leaving; ROUGH TEST: OK).
  heat.gd `_ground`: Law or Street 2+ outdoors and below PURSUIT_ALT, on foot or in anything but a ground vehicle on its
  wheels (that gets patrol.gd's cars instead, world.md; since 5 Dec `driving()` skips the squads) brings up to
  GROUND_SQUAD[level] of that side, topped up every GROUND_GAP s, 26-44 m off behind him; under 1 they leave
  (`clear(side, true)`: only squads heat.gd sent). `enemies.hunting()` keeps the heat from cooling; shooting while
  enemies are up adds no shot heat. foot.gd: `HANDLING` recoil/bloom per gun, spread from the hip and moving
  (`mount.spread_mult`, weapons.gd `_round`), pad aim help (LT snap SNAP_CONE, friction `look_scale` via player.gd
  `look`, magnet), `_marks` (machines + enemies.gd `marks`), hit and kill markers, melee (`melee`: V / pad B, unarmed
  only; a jab posed through hero.poser, PUNCH_DAMAGE). `scripts/foot_hud.gd` (main.gd `foot_hud`): reticle, hit marker,
  ammo panel, health bar, enemy markers, the hurt wedge. CHEATS SPAWN ENEMIES (three ahead, Clinkers and cops by turns).
  Tips gun2, shoot2, firefight, melee. Hooks: `LOWLIGHT_ENEMIES=n` (ahead), `LOWLIGHT_ENEMY_SIDE=law|street`,
  `LOWLIGHT_ENEMY_PASSIVE=1` (stand, do not shoot), `LOWLIGHT_ENEMY_AHEAD=m` (in a row dead ahead). Pictures with time
  in them need `--fixed-fps 60`. Test: /home/claude/ctests_fc/fight.gd (headless `--fixed-fps 60 -s`: an autopilot kills
  three, three cops kill him, a street person shot, a punch; FIGHT TEST: OK). Not done: enemy vehicles, real
  death clips or ragdolls (the limp pose is posed), multi-level paths (the grid is one floor near his level), witnesses
  remembering faces.
- `scripts/bogey.gd` - one hostile machine: `BOGEYS` (stats, guns, difficulty numbers) and `PARTS` (its
  low-poly mesh, built once per kind by `make_mesh`), JET-like kinematics, the state machine (patrol, pursue,
  evade, extend, regroup) and `_avoid_all` (ground and sea with `min_alt`, towers, a ray along the nose, the
  ceiling, the airspace edge).

## Air combat (how to extend)
- A weapon: an entry in weapons.gd `WEAPONS` of kind gun, missile or decoy; give it to a craft in its recipe's
  `weapons` (or a machine's `guns`). A new kind needs a branch in `fire` and its own flying function.
- A mount on something new (a ground vehicle, the player): `weapons.make_mount(node, muzzle, loadout, team)`,
  then `weapons.fire(mount, name, aim)`; add the node to combat.gd's `_refresh_targets` if it can be hit.
- An enemy: an entry in bogey.gd `BOGEYS` and its `PARTS` (keep under ~150 triangles, glow parts for the neon).
- An encounter: an entry in combat.gd `ENCOUNTERS`; `unlock` is the number of contracts won before it is offered.
- A gun for the hand: an entry in weapons.gd `WEAPONS` (kind gun; `pellets` for a scattergun) and, under the same id, in
  foot.gd `GUNS`, `ORDER` and `SHAPES`. A street machine: strays.gd `STRAYS` and `PARTS`. A pest site: strays.gd `SITES`
  (check it with /home/claude/ftests/strays/sites.gd: solid ground, outdoors, open air).
- Street machines (strays) do not shoot; enemies on foot do, and the player has health (`Game.hurt`, reprint). Guns on
  foot hit only `street` targets (strays, enemies, street people), never an air-combat machine (strays.gd entry above).
- Air combat stays opt-in: no machine spawns without a contract, heat (aircraft pursuit, world.md heat.gd) or the test
  hook. Violence against people is in and gore is allowed (GAMEPLAY.md, 30 Nov 2026): street people can be shot
  (enemies.gd); street traffic cannot be hurt yet, though the user wants it (user, 30 Nov 2026). The world is never in
  `targets`; rounds stop on geometry. No flashes over large parts of the screen (hit flash is the frame edge only).
