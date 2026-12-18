---
paths:
  - "scripts/player.gd"
  - "scripts/hero.gd"
  - "scripts/cig_machines.gd"
  - "tools/paint_character.gd"
  - "tools/swap_hero.gd"
  - "tools/hero_paint.gd"
  - "tools/paint_hero.gd"
  - "tools/bake_hero.gd"
  - "tools/import_anims.gd"
  - "tools/bake_figure.gd"
  - "tools/extract_stand.gd"
  - "tools/extract_walks.gd"
---
# The player on foot, his body, gestures and the hero tools

Moved from CLAUDE.md on 16 Dec 2026 (word for word, then corrected that day where it contradicted the code).
Claude Code loads this file when Claude reads or edits a file under `paths` above; the index in CLAUDE.md says
what is where.

- `scripts/player.gd` - player controller with a third-person camera (default) and a
  first-person one, interaction raycast, getting in and out of vehicles. Free look (`free_look` held): `look()` turns
  `free_yaw` instead of the body (full circle in third person, FREE_NECK in first), `_free_tick` eases it back.
  Momentum on foot (1 Dec 2026): horizontal speed eases toward the stick's ask (ACCEL 18 up, DECEL 30 down or turning
  back, AIR_ACCEL 4 in the air, so a running jump keeps its speed); clips and their rate follow the speed he really
  moves at (17 Dec 2026, `_gait`: walk to WALK_TOP 2.6 m/s, jog, the "run" clip, to JOG_TOP 4.0, sprint above, each
  held GAIT_BAND 0.2 past its line; before, walk and sprint met at 2.9 and the feet slid up to 0.72 m/s between,
  where neither clip can be played fast or slow enough), and coasting to a stop he faces the way he slides
  (`_travel_heading`). The third-person boom pulls in at once for a wall and eases back out (BOOM_OUT, `boom_reach`).
  Smooth motion (17 Dec 2026): he is drawn between physics ticks (physics interpolation, opted in here) and the camera
  is a top-level node `_frame_camera` places every frame from where his body is drawn, at `cam_pos` / `cam_rot` in
  his frame (what `_place_camera`, `look` and free look set). A turn from `look` lands in `turn`: in the view at once,
  in his heading at the next tick (`_physics_process`, then `_tick` does the rest; paused, `look` turns him at once).
  foot.gd draws the third-person gun at his drawn place (`_gun_local`); hero.gd's cigarette is not interpolated (moved
  every frame). Test: /home/claude/motion/smooth.gd (`--fixed-fps 144`, SMOOTH_TURN=1 sweeps the view; on open ground
  `LOWLIGHT_CAM="725,1.5,-280,0"`; LOWLIGHT_DRIVE=1 drives): the camera's step changes under 0.1 of itself a frame and
  the body shakes against it under 2 mm. Gait tests: gaits.gd (worst foot slide above 1 m/s), gait.gd (feet over a
  change; its slide numbers are noisy and only for comparing).
- `scripts/hero.gd` - (gait changes, 17 Dec 2026: `stride` holds where in each walking loop the left foot is furthest
  ahead, `_measure_stride`; `play` starts a new gait at the same moment of the stride as the old one) the player's stand-in body (`models/hero.scn`): idle, walk, run, sprint and
  jump clips (running plays "sprint": the user's Mixamo Sprint, 1 Dec 2026, natural pace about 6 m/s, player.gd SPRINT 6.2; "run" is kept for the jump's height and as the
  fallback; with a gun out he runs at ARMED_RUN 4.4 with the gun run clips), turned to face the way he moves, plus the gesture clips below (`has`, `once`). Feet on the floor
  (`_plant`, a SkeletonModifier3D run before the arm posing): each clip's height (`ground`) eases over the pose
  blend instead of snapping (since the 29 Nov swap every clip is stored standing on the floor), while on
  the floor no foot goes under it, coming down the feet meet the floor first (`floor_gap` from player.gd), and
  during a change between clips of different heights the feet alone set the height. player.gd sets `grounded`
  and lets the jump clip play its landing out when he stands still. Test: /home/claude/jtests/trans.gd
  (per-phase lowest foot and biggest one-tick hip step). Drawn like the
  street characters. Carries the cigarette (`show_cig`, moved to the RightHand bone each frame; drawn about
  twice life size so it reads at a distance).
- Gestures (player.gd): `perform(clip, then, lock, spot, from, time)` plays one; with no such clip in hero.scn
  the action just happens, so a missing clip never breaks anything. An interactable opts in with metas:
  `gesture` (clip), `gesture_time`, `gesture_first` (play, then run the action: the bed), `gesture_spot`
  (Vector4 feet + heading: lie on the bed) and `gesture_from` (negative = from the end). Wired: sit_idle
  (seated), typing / phone (held while the computer / phone is up, `hold_pose` from main.gd), lie_down (bed),
  fridge, eat (counters), interact (terminals, drops, cigarette machines), rail_lean (standing still at
  something waist-high, `_at_rail`), idle_look / idle_stretch / idle_chill (now and then when still), hard_landing
  (landing faster than HARD_FALL), smoke, turn_left / turn_right (setting off
  more than TURN_FROM behind). His walk and idle are the Male Locomotion pack's (4 Dec 2026, the user; tools/import_anims.gd
  `-- --force walk,idle`; the old ones are kept as walk_prev / idle_prev). CHEATS OUTFIT 1-10: hero.gd `LOOKS`
  ([outfit, head, face] from the street people's pack for his m_pants body), `apply_look`, `Game.hero_look` (saved).
  sit_ledge is imported but used by nothing (walk_rain, the hunched head-down walk, was removed from hero.scn on 29 Nov). Weapon clips (Mixamo, Y Bot):
  pistol_idle / aim / fire / walk / run / draw / holster / reload and the same eight for rifle_, played under the
  posed arms by foot.gd `body()` (pistol_holster, "Lower Pistol", does not move the hand and is unused). Clips come from
  tools/import_anims.gd; sources: ActionForge (CC0) and Mixamo, on the Y Bot.
- Smoking: `Game.cigs` (saved), `Game.buy_cigs` / `take_cig`, the "smoke" action (G, pad D-pad down; on foot
  only, the same button is flares in the air). `player.smoke()` lights one for SMOKE_TIME (or puts it out);
  smoke puffs go through `world.vfx.steam.puff`. No effect on stats.
- `scripts/cig_machines.gd` - the cigarette machines (13): ward noodle stall, Harbour Tower lobby, one by each
  usable market counter. Placed after the world is built at the first clear spot from a fixed list (physics
  overlap test, no RNG draws), so nothing else moves.

- `tools/paint_character.gd` - bakes vertex colours and outfit/hair masks (in UV2) onto the
  character from the two reference views in `tools/ref/`, writes `character_painted.res`.
  Rerun it after changing the FBX or the reference images.
- `tools/swap_hero.gd` - builds `models/hero.scn` (the current body, since 30 Nov: the street people's pack, look
  "m_pants,m_guard,m_head8,m_5" via `HERO_LOOK="body,outfit,head,face"`: textured through `tex` metas that hero.gd
  turns into materials, the head on a BoneAttachment3D, each limb's rest turned onto the clips' rig first (`_align`).
  Before that: a Meshy model in a black jacket) from `models/hero_src/hero.fbx` (rigged, Mixamo bone names) and the front picture
  `tools/ref/hero2_front.png`, keeping every clip the old hero.scn had. Raises the skeleton so the soles sit at y = 0
  (Meshy puts the origin at the hips), moves the mesh into rest space, paints vertex colours with `tools/hero_paint.gd`
  (below), retargets each clip by every bone's turn from rest in scene space (both rigs rest in an A pose), scales
  the hips, `speed` and `travel` by hip height, and stores each clip standing on the floor. Reads the clips from
  hero.scn itself, so to rerun it from scratch restore the pre-swap hero.scn from git first. To put on another body:
  replace the FBX and picture, re-mark `JOINTS` (in hero_paint.gd) on the new picture and re-measure its head rules. New clips still go in with import_anims.gd (same
  bone axis convention, Y along the bone).
- `tools/hero_paint.gd` - the hero's paint (29 Nov repaint). The Meshy model has no UVs, one fused shell, wrap-around
  shades and a high collar that the picture lacks, so laying the photo over the head smeared the face. Now the head,
  neck and hands are painted from rules in the hero's own space (metres, standing at the origin facing +Z): skin
  (`SKIN`), hair above a hairline arching from forehead to nape, shades (dark lenses and arms with a teal rim glint),
  ears left skin, lips a shade darker, collar (`_collar`) and shirt (`_shirt`) cut out by position. Clothes are plain
  `CLOTH` colours with grain; on front faces the picture only adds its folds (brightness against `SWATCH`) and teal
  piping. Every colour gets a soft baked light from above and in front. Head measurements come from front and side
  renders of this model; a new body needs them re-measured.
  `tools/paint_hero.gd` repaints models/hero.scn in place with it (mesh, skeleton and clips untouched, ~1 s):
  `godot --headless --path . -s res://tools/paint_hero.gd` (`OUT=res://...` writes elsewhere).
- `tools/bake_hero.gd` - (the body before 29 Nov) built `models/hero.scn` from the rigged source GLB (not in the
  repo): projects `tools/ref/hero_front.png` onto the model as vertex colours and keeps
  an idle pose, walk and run loops and a jump (run and jump are converted from separate
  Mixamo FBX files). The rig is Z-up, so root motion is removed in scene space; each
  clip records its natural ground speed, which `hero.move` uses to keep the feet from sliding.
- `tools/import_anims.gd` - adds Mixamo FBX clips to `models/hero.scn` without the source GLB: drop the
  files in `anim_src/` (git-ignored), `godot --headless --path . --import`, then run it with `-s`. File name
  becomes clip name; bones matched by name (any Mixamo prefix), rotations only (the hero keeps his own
  bone lengths), hips scaled by hip height; loops detected by first/last pose and played in place with a
  `speed` meta, one-shot clips keep their `travel`. Never touches idle/walk/run/jump; `-- --replace`,
  `-- --remove a,b`. Clips downloaded on another Mixamo character come out with arms ~10-15 degrees off
  (different rest pose); download them with the hero loaded in Mixamo.
- `tools/bake_figure.gd` - turns a textured, unrigged model into a vertex-coloured mesh
  (subdivides it, samples the texture, drops the UVs), to be stood in the world with
  `world._place_figure`. Nothing uses it at present (the test robot it made was removed); such a
  figure has no skeleton, so it is a fixed pose.
- `tools/extract_stand.gd` - makes `models/anims/stand.res`, her standing pose.
- `tools/extract_walks.gd` - turns Mixamo walk FBX files into small on-the-spot loops in
  `models/anims/`. The source FBX files are not in the repo.

## The third-person camera indoors (17 Dec 2026)
`_place_camera` sweeps a ball of CAM_RADIUS (0.2 m) against layer 1 only, in two legs: out to the shoulder, then back
(`side_share`, `boom_reach`, each pulled in at once and eased out at BOOM_OUT). The old single ray also hit layer 2,
the furniture's use boxes (housing build.gd LAYER_USE), and in a small flat pulled in until his head filled the
screen. A wall behind him now shortens only the back leg, so he stays left of frame; if the bent path leaves something
between his head and the lens it falls back to the straight arm. Nearer than CLOSE_IN (0.85 m, back out past
CLOSE_OUT) his head is shrunk away (`cam_close` -> hero.gd `headless`). Test: /home/claude/interior/cam.gd
(`LOWLIGHT_HOME=<id>`, headless): sixteen headings, "CAM TEST: OK" when the lens is never behind a wall.
