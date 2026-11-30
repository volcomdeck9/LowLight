# Street doors set into walls (exp-doors)

For CLAUDE.md, replacing the street-doors part of the homes.gd entry ("street doors (`_place_door`: ... so city
changes do not strand doors)"):

    street doors (`_place_door`, `_wall_door`): a listing's door names a zone, an index, a face and an offset (or
    the Crown deck, or the Heights), and the door is found at run time in a real building wall: in the city, a
    ground-floor bay from groundfloor.gd's record (`gf.bays`, the ward's in the world meta "gf_ward_bays"), best
    first those that already show a single door (stairs, closed, glass; ours covers it), never a noodle bar, an
    awning against it, the named block first and then the zone's nearest; failing that, a wall found by rays
    (`_cell_wall_spot`); on the deck a tower wall beside a raised street with the player's spot on the walkway
    (`_deck_wall`); at the Heights a village house on stilts, one door to a house, with steps up to its floor
    (`_heights_wall`). `_wall_spot` proves the wall (solid, flat, tall, nothing hung in front), keeps the spot
    between the wall and the kerb, out of carriageways and clear of lamp posts (solid or not: the ward's are read
    back by groundfloor.gd into "gf_ward_posts"), and snaps the door to the wall's face. `_build_door` builds it in
    a pivot facing out: the leaf let 0.03 m into the wall, the doors.gd frame standing 0.19 m out (as far as the
    ground floor's piers), lit bar, canopy under the fascia, solid steps where the floor is over 0.25 m above the
    ground. No random numbers. The furniture stalls are still found against the old free-standing door spots
    (`_pavement_spot`), so they have not moved. Check: /home/claude/drtests/doors.gd.

Not done: the deck's tower walls have no ground floors yet (groundfloor.gd), so the deck doors stand on a bare
wall; the stalls themselves are still booths on the pavement.
