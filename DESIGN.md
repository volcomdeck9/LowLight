# LOWLIGHT - design notes (v0.1)

## Pitch
You arrive in Tallow Ward, a sealed district of an off-world megacity, with 60 credits
and a rented one-room apartment. Earn enough each day to eat and make rent, then work your
way up from courier to owning a piece of the ward.

## Pillars
1. Street-level and small. One dense district beats a big empty city.
2. Money is the game. Every system feeds earning, spending or owing.
3. The look is the mood: low-res, neon, fog, stiff little people.

## Core loop (built in v0.1)
- Wake in your apartment (Unit 4-C) at 07:00. The computer shows your account. The day runs to 02:00 (about 9.5 real minutes).
- Take a parcel from the amber courier terminal, carry it to the marked drop box, get paid
  by distance.
- Eat at the noodle stall (12 cr) before hunger hits zero and slows you down.
- Sleep in your bed: rent (40 cr) is charged. If you can't pay, it becomes debt.
- Debt of 200 cr gets you evicted and the run restarts.

## Also built
- Atmosphere effects (vfx.gd): rain-wet streets that mirror lamps and neon as streaks (dry under the
  Crown's deck, where the rain also stops), steam from vents, noodle bars and rooftop stacks, a few
  failing or colour-shifting neon signs, blinking beacons and aircraft strobes, holograms (a turning
  figure over the Crown plaza, a glyph banner on the Spire, a koi over a night market, a brand emblem
  over the harbour), searchlights sweeping the clouds, spray behind fast cars, thruster glow and
  downwash under the hover craft, and a faint CRT finish (scanlines, edge fringe, vignette, a soft
  glow when lightning strikes).
- The Heights: a hilly island across the water to the north-west, reached by a causeway off the
  expressway ring. A seven-leg switchback (seven hairpins, barriers, lamps) climbs from a small
  shore village (charging canopy, stilt houses, jetty, courier terminal) to a summit lookout with a
  landing pad and observatory; a concrete flood channel runs down the valley from a dam and
  reservoir to an apron on the shore; sea cliffs and rock stacks on the far side, a radio mast on
  the second peak. Two drop points (HEIGHTS SUMMIT, HEIGHTS DOCK) join the courier work.
- Weight on hills: cars slow uphill and run on downhill (a little over top speed), bog down on open
  hillsides too steep for their tyres (road cars about 22 degrees, the RIDGE off-roader and DUNE RAT
  buggy about 35), go slower off the road, stay put where they are parked, and fly off sharp crests
  and drops on a ballistic arc and land on their springs.
- Curves across the grid: a four-lane boulevard with a lamp-lit median sweeps from north-west of
  Tallow Ward round the north-east coast into a roundabout whose island carries a light column
  (a drift spot; the four streets round its block join the ring); a crescent street wraps a small dark park with
  trees and a pond; an octagonal plaza with a kiosk, vending machines and banners opens at a
  crossing in the west. Buildings step back along the curves. Three drop points (ROUNDABOUT,
  BOULEVARD, CRESCENT PARK).
- Phone MAP app: top-down island map with the expressway ramps marked, destination list with distance and
  bearing, and a waypoint that shows on the HUD and clears on arrival ("Arrived: ...").
- Traffic on the expressway ring: cars and lorries in right-hand lanes that hold their pace, queue and brake for the player's vehicle (one held up beside it for two seconds drives on through); the ring's bends are banked.
- Night markets: eleven blocks (two of them rough dock fish markets) are narrow lit lanes of
  bodegas, noodle bars, stalls, kiosks and carts under lanterns and banners, with sign gates on
  the street. Each has a noodle counter that sells food like the ward's stall. About two in five
  ordinary blocks have kiosks, vending machines, carts or signs on the pavement.
- Gamepad support alongside keyboard and mouse: analog stick and trigger driving, right-stick look,
  menus and poker playable with the pad alone, and prompts that show pad button names while a pad is in use.
- Computer poker: five-card draw (Jacks or Better) for credits, bets of 5 to 50.
- Ten drivable vehicles parked around the ward (supercar, saloon, city pod, pickup,
  courier van, off-roader, muscle coupe, shuttle bus, buggy, motorcycle). They are free
  and always there for now; buying, fuel and damage are not modelled.
- Street characters (walkers and dancers with varied looks) exist but are switched off for now.
  The original girl is in the apartment at the start, standing by the bed.
- A TV-headed robot stands in the corner of the apartment (a fixed pose; not rigged yet).
- A hover car (HALCYON) outside the apartment: rolls on four thruster pods, which fold flat
  to lift off; hover flight, rooftop landings, cockpit and chase views, flight HUD.

- Drifting: ground cars slide when the handbrake (Space) breaks the tyres loose, with tyre
  marks, smoke and a drift score. Each vehicle slides differently; the motorcycle does not.

- The island: Tallow Ward is now one district of an island about 500 m across, ringed by a
  seawall and open sea. Districts: the Crown (downtown towers around the 270 m Spire),
  housing blocks, the docks (sheds, containers, cranes, piers), and a stepped arcology.
  23 building faces. Nothing outside the ward is interactive yet.
- Sky and weather: smog-lit night sky with a ringed planet, moon, drifting cloud, lightning
  and rain; air traffic in fixed lanes; haze that thins as you climb.
- The hover car can fly anywhere over the island and sea (ceiling 320 m, airspace limit
  640 m from the centre) and set down on the water.
- A stand-in player body with a third-person camera (C switches to first person): idle, walk, run (Shift)
  and a running jump (Space).
- Two more vehicles south of the apartment: PETREL, a tilt-wing flyer, and LANCE, an
  open-wheel track car.

- Home is now a penthouse on Harbour Tower on the east coast: glass wall onto the sea, balcony,
  landing pad with the hover car, kitchen (cheap meals), bed, computer, courier uplink. A lift
  goes to the street below and a tube to Tallow Ward.
- The loop: take a contract (three on the computer's JOBS screen, or a random one from any amber
  terminal), carry it across the island, beat the express clock for +50%, get paid. 22 drop
  points, three of them reachable only by air. Deliveries raise your rank (five ranks, +15% fees
  each). Money goes on rent, food and instalments on the lease; paying off 4,000 cr ends the rent.
- Atmosphere pass: glowing kerb lines per district, a lit coastline, rooftop clutter and neon,
  twice the street lamps, hover traffic threading the streets, a far city across the water.
- A phone (Tab, on foot): a slim handset that slides up over the game. Its GARAGE app lists
  all thirteen vehicles with their distance and has any of them delivered to the nearest
  street, free for now. MAP, MESSAGES and BANK are placeholders.
- An elevated expressway: a 1.7 km ring on pylons just offshore, 14 m up, four lanes, lit
  and neon-lined, with a cable-stayed bridge across the harbour mouth. Four slip roads climb
  to it from coastal streets (north, east, south, west) and merge alongside. Ground cars
  climb, pitch and drift on it; a car that goes into the sea is salvaged back to the road.
- The Crown's upper level: downtown is layered. A second street level 12 m up threads between the
  towers round the Spire (three loops and two spurs, thirteen raised streets), with two ramps up from
  the street, lift booths, railings, lamps, kiosks and a feature plaza beside the Spire on a podium
  where a tower stood. Under it the streets are a covered under-city: wet road, columns, ribs, pipes,
  warm lamps slung low and neon on the tower bases. Eight landing pads hang off the towers between
  28 m and 145 m; two have lifts down to the deck, four are air-only drop points, and two more drop
  points are on the deck.
- Air combat, opt-in: the two aircraft have a second flight mode, JET (arcade jet-fighter flight for a
  pad: bank and pull, triggers for speed, bumpers for rudder, a boost), and carry a cannon, homing
  missiles and decoy flares. Unmanned machines (TICK drones, VANE interceptors, the CARAPACE gunship)
  only appear for a combat contract taken on the home computer, or the test hook.

## Air combat
The city stays a life sim: nothing shoots unless the player asks for it. A combat contract on JOBS
names a fight off the coast (a drone swarm, a pair of interceptors, a gunship with escorts, unlocked
in turn by contracts won) and pays more than courier work, with repair bills as the risk. Fly an
aircraft to the marker, switch to JET, clear the sky. Targets are always machines; rounds stop
harmlessly on the city and never touch traffic or people. Losing is never game over: the craft is
disabled, falls, and is towed to the penthouse pad and patched up for a fee, and the contract
fails. Landing on any pad rearms for free and mends the hull for credits. Feel goals: readable
fights at 320 x 240 (big target boxes, a lead pipper, one clear warning at a time), energy that
matters lightly (climbs and hard pulls bleed speed, dives build it), enemies that fly by the same
rules as the player and miss like people do.

## Next steps, in order
1. Sound: footsteps, city hum, terminal beeps, one music loop.
2. A second job type with a different rhythm (e.g. repair minigame or stall shifts).
3. Shop interiors and an inventory: buy goods low, sell high between vendors.
4. Housing ladder: room -> apartment -> penthouse, each with storage and a bonus.
5. Owning a business: buy a stall, stock it, collect income overnight.
6. NPC dialogue, a debt collector, and a handful of named characters.
7. Give the other districts things to do: jobs, shops and drop points outside Tallow Ward;
   landing pads; names on the HUD as you cross between districts.

## Open questions
- Final title.
- Is there combat or crime, or is it purely economic? (Air combat against machines is in, opt-in;
  nothing on foot.)
- Fixed story arc, or open-ended sandbox with goals?
- Does the day/night cycle change the light, or is the island always dark?
- First person or third person as the main view?
