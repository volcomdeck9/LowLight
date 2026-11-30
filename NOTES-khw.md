# Piece 2 highways (branch exp-k-hw): what CLAUDE.md gains

For the supervisor to fold into CLAUDE.md (not edited here).

## roads.gd entry
- `all()` now appends `Highways.routes()`, then `Highways.kiln_routes()` (piece 2), then `KilnRoutes.routes()`.
- Supports: besides district streets, no column stands inside Kiln Stack's Midline footprint (any cell
  `plan.mid_block` says is decked: the decks' own columns carry them) or within KILN_COL_R + 0.5 + half a pier
  + 0.5 of a `plan.kiln_columns()` spot (`_kept` = `_street` or `_kiln`). Applies in roads-only tests too.

## highways.gd entry (add under the piece 1 routes)
- Kiln's portals (plan.KILN_PORTALS) give the heading a street LEAVES the district along (the opposite of
  plan.PORTALS' convention, where the heading is the way you drive off the ramp). Piece 2's routes arrive the
  other way: their last spans lie on the portal street's line and end at the portal (`_into`).
- "north bridge" (3+3, 25 m): diverges from the ring's north side (outer edge) going east, run 60 m over
  x -96..-33 (z about -250..-265, on the end of the ring's NW corner); a 147 m left sweep (centre (-63.3, -408.4))
  round to heading 18, a 55 m straight on the line of Kiln's deck street u = 0, narrowing to 16 m
  (KILN_STREET: the third lanes end) over its last 45 m; level at 14 throughout; ends at "kiln mid south"
  (93.03, 14, -415.44). 273 m.
- "kiln link" (3+3, 25 m): diverges from the north spur stub's west side going north (run z -112..-157, just past
  where the knot flyover merges in), leaves it at about 11 m, 156 m straight NNW over the Saltflats' north-west
  corner and the seawall, a 240 m left bend (centre (303.7, -254.7)) over the water and over the causeway
  (headroom about 10 m), 50 m straight on Kiln's deck street v = 0, narrowing to 16 m; climbs gently (under 1%)
  back to 14; ends at "kiln mid east" (330.21, 14, -498.2). 499 m. Its last ~90 m are over Kiln's land (u 200..290)
  above the ground street v = 0: its bents there straddle that street once kiln.gd answers `on_road`.
- "kiln causeway" (2+2, 14 m, lane_w 3.4, median 0.4: a double centre line like the Saltflats' streets): starts
  under the Saltflats' x = 600 street at z = -318, runs out through the seawall (z -338) level, a left bend of 80 m
  (centre (520, -345.15), 0 to -114 degrees) and a right bend of 80 m (centre (454.92, -491.31), 66 to 108) back onto
  the line of Kiln's ground street v = 48, then down; deck 2.0 m over the water (the sea is at -0.45), no pylons
  (the sides run down to the sea: an embankment), warm lamps, bank 4; 10 m level at -0.08 before
  "kiln ground east" (391.46, 0, -427.82). 286 m. (A single bend would be about 40 m radius: the portal street's
  line passes only 22 m north of the bridgehead.)
- `KILN_THROUGH`: [["north bridge"], ["kiln link"]], one traffic chain each.

## saltflats.gd entry
- `PORTAL_STREETS` "flats north" now runs from (600, -306) to (600, -345), out through the seawall; its bridgehead
  barriers and lamp are gone (only "flats south" keeps them). `_seawall` leaves out every wall segment (parapet,
  outer face, invisible wall, lamp-dot) where a road deck lower than 4 m crosses it (`w.roads.deck_height`, reach
  0.8 m): the causeway's opening, about 16 m.

## traffic.gd / world.gd
- world.gd runs four traffic chains: the ring, `Highways.THROUGH`, and one per `Highways.KILN_THROUGH` entry
  (north bridge about 24 vehicles, kiln link about 34; PER_LANE_KM as before). traffic.gd itself is unchanged.

## Camera spots
- North bridge deck (eye.gd): EYE="2,17.5,-272" AT="88,13.5,-405".
- Kiln link bridge: EYE="527,13.6,-353" AT="445,12.5,-455".
- Causeway under the link: EYE="540,3.5,-424" AT="470,8,-412".
- Saltflats north bridgehead: EYE="603,1.7,-296" AT="590,1,-380".
- High oblique of all three: EYE="300,420,-60" AT="300,0,-400" FOV=75.

## Tests (outside the repo, /home/claude/khwtests: copies of /home/claude/hwtests, extended)
- check.gd: also checks plan.KILN_PORTALS (heading taken either way along the portal street).
- drive.gd: PATH_TRIP=north (ring -> north bridge -> portal), kilnlink (ring -> east bridge -> flyover -> spur ->
  kiln link -> portal), causeway (Saltflats street -> causeway -> portal). The sea test is now y < -0.3 (a causeway
  foot lies at -0.08). Without Kiln's decks and land the trips stop at the portals.
- inspect.gd (ROUTES=a,b EVERY=n): sections with grade, tilt and turn radius. roads_meshes.gd: roads' and the
  districts' meshes with their AABB centres, to place changed batch meshes in a dump diff.
