---
paths:
  - "scripts/world.gd"
  - "scripts/contracts.gd"
  - "scripts/heat.gd"
  - "scripts/patrol.gd"
  - "scripts/home.gd"
---
# The ward, courier work, heat, patrol and the penthouse

Moved from CLAUDE.md on 16 Dec 2026 (word for word, then corrected that day where it contradicted the code).
Claude Code loads this file when Claude reads or edits a file under `paths` above; the index in CLAUDE.md says
what is where.

- `scripts/world.gd` - generates Tallow Ward (the four by four blocks around the origin), its
  props and lights, and runs the courier work: quotes, the three offers on the computer,
  terminals, drop points, the target marker and beam. `APT` is the penthouse floor.
  `summon_vehicle(car)` puts a parked vehicle in a lane of the land street nearest the player (`_summon_from`), but a
  landing pad comes first (4 Dec 2026; the user: at the penthouse the car came to the street): `_pad_near` gives the
  penthouse pad while he is within PAD_PULL (26 m) of it at its level, an upper.gd tower pad within PAD_NEAR (9 m), or
  the HARROW's hangar ring (HANGAR 07's floor and 6 m round it); anything that flies or a road car that can hover
  (`hover_able`; never a boat) is set down there, and a parked vehicle on that pad (the HALCYON on the penthouse's) is
  sent to the street first (if that fails, the summon goes to the street). Test: /home/claude/htests/summon.gd.
- `scripts/contracts.gd` - (1 Dec 2026) the contract framework's first layer (GAMEPLAY.md "one verb, many flavours"):
  `FLAVOURS` (mail, medical, evidence, corp, street, run: label, side, pay `mult`, `rep`, `weight`, `min_rep`). world.gd
  `quote(from, drop, flavour)` prices a courier job by distance x mult x `rep_bonus(side)`; offers and terminal jobs pick
  a flavour from their own RNG (`_job_rng`, `Contracts.pick`, tipped by reputation). `Game.deliver_parcel` adds the
  STYLE pay (drift points scored while carrying, `Game.note_style` from car.gd, up to STYLE_CAP of the fee) and the
  side's reputation (`Game.add_rep`: its rival loses a third; a new standing word is announced). The JOBS rows show
  the flavour and side; the HUD line names it.
- `scripts/heat.gd` - (1 Dec 2026) heat and pursuit, first pass: `world.heat`. `Game.heat` {law, street} 0..5 (saved;
  `add_heat`, `heat_level`, cools HEAT_COOL a game minute, HIDE_MULT faster indoors, never while a pursuit is on you;
  sleeping halves it, and at RAID_AT 3+ a raid takes half the wallet; BANK app rows PAY LAW FINES / PAY STREET TRIBUTE,
  FINE_PER_LEVEL a level). Crimes: guns fired on foot in the open outside a pest contract or practice (SHOT_HEAT, up to
  2), hot cargo (Street-side contract flavours) scanned by patrol drones (SCAN_EVERY / SCAN_CHANCE: Law +1), evidence
  runs (Street +1). Pursuit: Law 2+ while flying above PURSUIT_ALT spawns WAVES through combat.gd `spawn` with
  `combat.pursuit` set (downing one: Law +0.5; they peel away under heat 1). Ground pursuit on foot is `_ground`
  (combat.md, on-foot combat). HUD heat bars.
  Driving a ground vehicle (`driving()`: on its wheels, not an aircraft, boat or road car in HOVER), Law 2+ sends patrol
  cars (below) and no one on foot from either side (`_ground` skips while driving; on foot it is as before).
- `scripts/patrol.gd` - (5 Dec 2026; the user: cars only for now, no foot interaction; corps that suck the life out of
  everyone) `world.heat.patrol`: the corps' driverless BAILIFF units (vehicles.gd `bailiff()`: the MERIDIAN's frame,
  graphite, no cabin, violet trim, a roof bar pulsing slowly violet to white; not in `all()`, so not in the fleet,
  GARAGE or LOWLIGHT_DRIVE; own `seed`). heat.gd `_patrol` asks for UNITS[level] at Law 2+, keeps what is out at Law 1,
  sends them home under 1. A pool of POOL car.gd vehicles built on first need (own RNG, after the city: nothing moves),
  hidden and PROCESS_MODE_DISABLED when off. car.gd `ai` {throttle, steer, handbrake} drives a car with nobody in it
  (read where the pad is read when `driver` is null; such a car never rests). The brain: `trail` (his vehicle's floor
  points every TRAIL_STEP m, ids `_trail_base` + index) is where they come on (`_trail_spot`: RESPAWN_BACK m back, out of
  the camera's frustum or hidden from it) and what they follow (`_target`: point to point, skipping ahead to one in clear
  view; slowing for a bend ahead); within DIRECT_R with three clear rays they cut straight at him and where he is going;
  `_feel` (three nose rays) steers off walls; brake and handbrake for sharp turns; stuck -> back out; BOX_R: beside him
  stopped they hold. Too far (RECYCLE_FAR), blind (RECYCLE_UNSEEN) or stuck three times, and out of view, a unit comes
  back on his trail, unless they have lost him (`_lost`: no unit saw him for LOST_AFTER; no new units either, until one
  sees him again or the heat rises), then it is taken off. `seeing()` keeps heat.gd's heat from cooling. Busted: under
  BUST_SPEED with a unit within BUST_R for BUST_TIME: a fine of Game.FINE_PER_LEVEL a level (rounded up; wallet, bank,
  the rest to debt), Law 0, the units leave. Ramming one: Law RAM_HEAT. On foot they hold where they are. A reprint
  clears them (`clear`). CHEATS +1 LAW HEAT, CLEAR HEAT. Tip "patrol" (driving with units chasing).
  Tests outside the repo: /home/claude/ptests/patrol.gd (headless `--fixed-fps 60 -s`, LOWLIGHT_DRIVE=1, LOWLIGHT_NPCS=off,
  LOWLIGHT_CAM="725,0,-280,0"; STAGE=straight (come on behind out of view, catch him stopped, bust, leave), corner (follow
  his trail round a ward corner), lose (moved out of reach: heat cools, units go); PATROL TEST: OK), shot.gd (a picture,
  works on older builds too). Not done: street-side (gang) cars, the tow drone, spotter drones, EMP, road barriers,
  traffic lights, the bounty on the holograms; units do not use traffic.gd's lanes or obey anything; they only follow
  where he drove.
- `scripts/home.gd` - the player's penthouse on Harbour Tower (block `Island.HOME`, floor at
  60 m): room, glass wall, balcony, landing pad for HALCYON, furniture, bed, computer, fridge,
  courier uplink, lift (to the tower's street door) and tube (to Tallow Ward). Positions are
  relative to `world.APT`. `world.indoors()` says where it does not rain.
  Corner glass (5 Dec 2026; the user: his favourite room because the glass uses the city, wants it panoramic): the
  north wall is glass from x = N_WIN[0] (0) over a 0.95 m sill (the desk sits under it), the south wall from S_WIN[0] (1)
  to the floor, both up to HEAD 3.1 (`_side_wall`: head, sill, mullion, transom, invisible pane); island.gd
  `_home_tower` cuts its cladding to match (layout dump: only that island batch and the penthouse's meshes change).
  The shell is the housing's 512 px plaster and boards laid in the world (`_laid`: world_uv from interior_tex.gd
  `metres`); the old 64 px painters still run for their draws. `_shade`: housing/shade.gd's contact shadows and corner
  strips from a hand-made wall record (corner glass as holes) and furniture footprints.
