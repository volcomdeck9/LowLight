---
paths:
  - "scripts/story/**"
  - "scripts/cast.gd"
  - "scripts/cast_sim.gd"
  - "scripts/talk.gd"
  - "scripts/talk_lines.gd"
  - "scripts/act1.gd"
  - "art/portraits/**"
---
# The story: places, the cast, talk and Act 1

Moved from CLAUDE.md on 16 Dec 2026 (word for word, then corrected that day where it contradicted the code).
Claude Code loads this file when Claude reads or edits a file under `paths` above; the index in CLAUDE.md says
what is where.

- `scripts/story/west_shore.gd` - the start: Kiln's natural west shore round local (u -290, v 8), in its own frame (x along
  the shore, z to sea; `coast_z`). Nell Harrow's shack on blocks and stilts (cot, stove and pot (eat 4 cr), mending bench
  and stool (sit), shelves, radio (on/off), chalk board, hurricane lamp, a plank door that swings), the squat lean-to
  (mattress: Game.sleep with lie_down; camp stove 2 cr, stash, jacket, Nell's note, bulb), the shore nets (racks,
  skiff, gutting table, catch crates, brazier and its seat, sodium pole) and a rickety jetty (sit at the end, notice).
  `nets_action` (Callable) is the nets' hook for fishing. kiln.gd leaves out its coast wall and boulders inside KEEP;
  the site's own invisible wall stands a metre out, open onto the jetty. `covers` = the two rooms. Spots: nell_shack,
  squat, squat_bed (NEW GAME wakes here), shore_nets, jetty_end, nell_cot, nell_stove, nell_door, brazier,
  gutting_table, boat. Checks: /home/claude/stests_west_shore/use.gd, multi.sh (pictures).
- `scripts/story/pike.gd` (+ `pike_kit.gd`: bevelled-box/plate/cylinder batches and the small painted textures) - Sgt.
  Pike's flat: a street door covering one shopfront bay of the Midline building on block (-3, 0)'s north face (local
  about (-110.6, 9.5), found from kiln_deck_build.gd's bay rule), teleporting to the one-bedroom at interior slot 6 (own
  light list; its steady lights also in the island pool). Uses: sofa, TV, lights, coffee, leftovers, bed (lie_down),
  flavour reads, and four clues that set Game.social["story"]["pike_clue_cash|phone|ledger|roan"] (all four:
  "pike_bent_known"). sites.gd `covers` (and world.gd `indoors`) count its interior as indoors. Spots: pike_flat,
  pike_door, pike_sofa, pike_bed, pike_kitchen. Check: /home/claude/stests_pike/check.gd.
- `scripts/story/roan.gd` (+ `roan_kit.gd`: triangle/chamfered-box/prism/ring/rope batches) - Roan Shale's boat, a ~13 m
  converted trawler moored on Kiln East Quay at local v about -55 (site frame from kiln.gd `coast_r`; KEEP the quay strip),
  bobbing (`hull` node, visual only), and the quay by it (bollards and lines, lamp post, fuel pump, bench, crates, drums,
  nets, harbour light). Walkable: gangplank over the quay wall (kiln.gd's invisible coast wall is cut 1.2 m wide there,
  `_open_wall`), aft deck, cabin (bunk, galley, crates, floor hatch over a hidden compartment, guitar) and wheelhouse
  (helm, radio, chart table). Uses: gangplank, cabin door, helm (`helm_action`: the sea-runs hook), radio, charts, bunk
  (Game.sleep; `bunk_ok` for Roan's say-so), galley (5 cr), hatch, guitar, cargo, bench (sit), pump. Spots: roan_boat,
  east_quay, helm, bunk, gangplank_top, galley, chart_table, cabin, quay_bench, quay_pump. Check: /home/claude/stests_roan/use.gd.
- `scripts/story/market.gd` (+ `market_tex.gd`: ice, fish, chalk board, camera feeds, cards, ledger, notes, beads, rug)
  - the KILN NIGHT MARKET's story places, drawn in Kiln's local frame into its own batches (lights in the island pool):
  the walk-in NOODLE BAR on block (-1, 0)'s v = 0 face (counter, seven stools to sit on, kitchen of pots under a hood,
  menu boards, a back door that swings), TALLY's BOOTH through the bead curtain beside it (horseshoe bench, card table,
  ledger, cash box, burners, safe, lane feeds) and NELL's FISH STALL in the lane behind. Uses: eat at the counter,
  sit (stools, booth, guest stool), ledger pages, Tally's table opens the deck's POKER, fish skewer (FISH_COST), reads.
  KEEP covers both; kiln_ground.gd builds the kit pieces under it into nothing (`_kept`), so no RNG moves. Spots:
  noodle_bar, noodle_stool_a/b, noodle_cook, tally_booth, booth_guest, booth_side, booth_door, market_stall,
  market_lane, bar_front. Check: /home/claude/stests_market/use.gd (MARKET TEST: OK, prints Kiln ground's RNG state).

- `scripts/cast.gd` - (1 Dec 2026, GAMEPLAY.md "People and interactions" chunk 1) the named people: `PEOPLE` (NELL, TALLY,
  VEYA, PIKE, GUS FERRO, MIREN, ROAN: name, role, side, home, daily `round` [from hour, to hour, place, activity], likes,
  hates, traits, `links`, favours, `start` bond/trust, fixed `look`), `PLACES`, the bond/trust/rep words, and the helpers
  that build and repair `Game.social` (`fresh`, `repair`: a save without it gets a fresh cast, unknown people are dropped,
  new ones added, values clamped), `where_at(id, hour)`, `audit()`. Static only: no nodes, no RNG. `Game.social` is saved
  under "social" and reset by NEW GAME. Test: /home/claude/ctests/social.gd (headless `-s`, own XDG_DATA_HOME: SOCIAL TEST: OK).
- `scripts/cast_sim.gd` - (chunk 2) `world.cast`, made in world.gd `_ready` after the crowd, set up deferred (it searches
  the built collision). Each of the seven stands at the spot their round names for the hour (`hour()` from `Game.minutes`),
  in the pose of their activity (`POSE`, `POSE_FOR`; people.gd POSES); asleep or on a night run (`HIDDEN`) they are not
  drawn. A story site's `spots` entry (story/sites.gd `spot`) wins outright; otherwise places resolve once into spots on Kiln (`SPOTS`: a local (u, v) hint, a shore line walked in from the sea, or the
  nearest recorded garage's forecourt; `_find` rays for a floor, a capsule for room, off the carriageway, SPACING from
  others at the same place; `_drawn` lifts feet from Kiln's flat collision to the drawn pavement or yard). Someone is
  moved only while the player is NEAR (70 m) from both spots (story and date pins: as soon as neither spot is in the
  camera's view, `_seen`); they do not walk between places yet. Bodies come from
  people.gd `person_look` with materials of their own, lit from the island's pool where they stand. `marks()` feeds the
  phone's MAP (people met at Friend or more: a filled amber dot, hollow while asleep); CHEATS has MEET THE CAST.
  `LOWLIGHT_CAST=off`, `LOWLIGHT_CAST_LIST=1` (where everyone resolved), `LOWLIGHT_CAST_HOUR=h` (pins the hour: pictures).
  Test: /home/claude/ctests/cast.gd (headless `-s`: CAST TEST: OK).
- `scripts/talk.gd` + `scripts/talk_lines.gd` - (1 Dec 2026, GAMEPLAY.md chunk 3 first pass) the talk ring: the use control on
  one of the seven (cast_sim.gd's "Use" body, layer 2, tip "talk"; `cast.talk_to`) opens a ring of TALK, JOB (job givers),
  GIVE (20 cr, a cigarette, the best fish in the cooler (`fishing.give_best`), or a gift carried in `Game.gift_items`:
  likes/hates move bond; cash to Pike/Veya cools their heat a level), ASK (Friend; favours a week: meal, patch-up,
  law/street heat work, the rest are lines), HIRE (stub, greyed below trust 50), DATE (Close: `DATES` sets a meet in
  Game.social["meets"] and a text in ["texts"] (the phone's MESSAGES app); be within DATE_NEAR of them between the hour
  and DATE_LATE after it and `play_date` runs the scene (+bond, dates, state flirting/seeing); missed: -6 and a text;
  cast_sim.gd `date_pins` holds them at the place), THREATEN (-20 bond; nerve 0.5 or under with a "cave" line gives
  something up; the rest refuse: -30 bond and -10 trust in all, Pike adds Law heat 1, Veya Street heat 1; hidden for Pike
  on patrol). What someone answers to a gift or a favour stays up until the next press; THREATEN pays once in SHAKE_DAYS (7). Gifts are bought at the odds-and-ends crate by Nell's fish stall (story/market.gd `_gift_crate`, tip
  "gifts") through `open_shop` (`GIFTS`: tag, what, price). The conversation box is sized to its wrapped lines. D-pad or a stick
  flick picks (keys WASD), A / E chooses, B / Esc leaves; main.gd sends it every event raw while `talk.is_open`; time stops
  (Game.paused). Conversations: talk_lines.gd nodes (1-4 lines, 2-3 replies with hidden bond/trust/next/do); the first
  TALK of a day is +2 bond and the next daily node, later ones a short line. Tip "talk_ring" (tips.gd `_wanted`).
  `LOWLIGHT_TALK=<id>[:talk|give|ask|job|threaten]` stands the player before them and opens the ring.
  Portraits (5 Dec 2026; the user: a picture beside the text instead of animated talking): the conversation box draws
  `art/portraits/<face>.png` (`PORTRAITS`, `portrait(id, mood)`, cached) at PORTRAIT 176 px on the left and moves the
  words over; `face` is the cast id for their lines, "you" for the GIVE / ASK menus, "" for the gift crate. A line node's
  optional "mood" tries `<id>_<mood>.png` first. No picture: the box is exactly as before. The user supplies the
  pictures (art/portraits/README.md). Test: /home/claude/ptests/box.gd (draws the box on a backdrop, OUT=png WHO=id
  GIVE=1 MOOD=m; xvfb-run with --rendering-driver opengl3).
- `scripts/act1.gd` - (`world` child "Act1", made in main.gd `_ready`) Act 1, THE CATCH: Game.social["story"]["act1"] steps
  nets -> hide -> tally -> buyers -> car -> done (NEW GAME sets "nets" in `Game.reset_game`; saves without the key are never
  put in it). `node_for(id)` says which talk_lines "story" node TALK opens with, `act(do)` runs a reply's beat (haul, lie_low:
  skips to 18:00 in the squat, broker, heard_*, sell_veya|pike|keel: price less Tally's 10% plus 15 rep with that side).
  cast_sim.gd `pins` keep the needed people in place whatever the hour. HUD line "STORY > ..." (`hud_line`), amber beacons
  over targets, the case prop (gutting table, then by the mattress). story/miren.gd `buy_junk_car` charges JUNK_PRICE and
  calls `car_bought`: the DREGS (PIP's frame, own seed 5301) on the forecourt, appended to world.cars (re-made on load from
  story["junk_car"]); the hatch in bay B (drawn into miren_kit tier PARTS, its own node `parts_car`) is hidden then
  (`show_parts_car`). `LOWLIGHT_ACT1` sets `Game.no_save`: a forced step is never written into the save. `LOWLIGHT_ACT1=<step>` forces a step. Test:
  /home/claude/talktests/act1.gd (headless `--fixed-fps 60 -s`, own XDG_DATA_HOME, BUYER=veya|pike|keel: ACT1 TEST: OK).
- `scripts/story/` - the story's places (sites.gd registry; one script per site, KEEP footprints Kiln's ground leaves empty).
  - `clinker.gd` (+ `clinker_kit.gd` mesh/texture kit, `clinker_garage.gd`) - the CLINKER crew: their two-storey tenement on
    Sump block (2, 0)'s v = 48 face (opening steel door, den with sofas, pool, dice, darts, bonnet bar, gun rack, crates,
    switchable screen; Veya's room upstairs: desk under the Sump map, lamp switch, cot, window) and their chop shop on the
    outer streets (block (-2, -3), off u = -96: lift that lowers, roller door, engine stand, booth, bench `repair_action`,
    stash). Local-frame root node, own lights per interior, `crowd` spots for kiln_crowd.gd. Test: /home/claude/stests_clinker.

- `scripts/story/` - the story's places (sites.gd: KEEP, build, light, spots, map_marks), one script each:
  - `clinic.gd` (+ `clinic_kit.gd`: chamfered boxes, lathes, rods, panels batched per material in the site frame;
    `clinic_tex.gd`: stained tile, floor, cross sign, posters, monitor, tank fluid, Keel keepsakes, cached) - DR. FERRO's
    clinic, a walk-in tenement on Sump block (0, 1)'s north face (local u 13..27, v 56.4..65.4, under SUMP_TOP): street
    door that swings, cross sign; waiting room, surgery, REPRINT room (print tank, chip reader, gurney), Ferro's cot.
    Own inside light list (also pooled, but the stuttering tube). `patch_up(fee)` (the chair; for the health system).
    Spots clinic, clinic_door, ferro_cot, reprint_wake (the player's yaw: main.gd sets rotation.y from it), clinic_hatch,
    clinic_waiting, clinic_gurney, clinic_tank, clinic_inside. Check: /home/claude/stests_clinic/check.gd.
  - `miren.gd` (+ `miren_kit.gd`: batched boxes/chamfered boxes/cylinders/panels in the site frame, two low-poly cars,
    a 512 atlas of posters and boards) - MIREN's garage LOOPSIDE AUTO, Kiln block (2, 2) (local u 112..134, v 106..122,
    forecourt to the Loop): racer on a lift, the junk car for sale (`buy_junk_car()` hook, flavour for now), dyno, tool
    wall, parts cage, coffee corner, race board; her room upstairs (bed nap, record player, helmet). Spots miren_garage,
    miren_room, junk_car, forecourt + miren_bed/sofa/bench/desk/records/counter/smoke.
