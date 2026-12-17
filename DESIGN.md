# LOWLIGHT - design notes

The agreed gameplay direction (30 Nov 2026: rise from the slums on either side of the law, height is class,
factions, heat, reprint, relationships, businesses) is GAMEPLAY.md. Where this file disagrees with it, GAMEPLAY.md
is the direction for new work; this file describes what is built.

## Pitch
You start in an island city of an off-world megacity with 60 credits and a squat on Kiln Stack's natural west shore,
next door to Nell the fisher (NEW GAME since 1 Dec 2026: GAMEPLAY.md's slum start; a first launch with no save, and
old saves, still begin in the Harbour Tower penthouse). Earn enough each day to eat, lease the penthouse (a 1,200 cr
deposit at its street doors, then 40 cr a night until the 4,000 cr buy-out), and work your way up from courier to
owning homes and a piece of the city, on whichever side of the law you choose.

## Pillars
1. Street-level and dense. The city has grown from one district to an island and the Heights, but every
   district should be packed and lived-in rather than big and empty.
2. Money is the game. Every system feeds earning, spending or owing.
3. The look is the mood: Shenmue-era shapes with sharp, detailed surfaces, neon, fog, rain.

## Core loop (first built in v0.1; the slum start, the 24-minute day, the wallet and bank and the reprint since 1 Dec)
- Wake at 07:00, in the squat or (once leased) the penthouse. A day lasts about 24 real minutes. There is no hard
  cutoff: an empty energy bar passes you out where you stand.
- Take a contract (JOBS on the computer or the phone, or an amber courier terminal), carry it to the marked drop, get
  paid by distance. Contracts have a flavour and a side (Law, Street, Spire) whose reputation they move.
- Eat at a noodle counter (12 cr) or your own fridge (6 cr) before hunger hits zero and slows you down.
- Sleep: the squat is free; the penthouse charges rent (40 cr) until the lease is paid off; an owned home charges its
  service fee instead. The bill comes out of the wallet, then the bank. If you can't pay, it becomes debt.
- Debt of 200 cr gets you evicted and the run restarts at day 1.
- Die (shot, a bad fall) and you are REPRINTED in a new body at Ferro's clinic: the wallet and any cargo are lost, the
  job fails, and the body costs a fee. The bank is safe.

## Also built
- The look, third pass (in progress): a clean picture since 88cc46f (the user's call after the first playtest):
  no chunky pixels, wobble, dither or scanlines; the 3D view is drawn at the window's own size with smooth edges
  (1280x960 to start on PC, any screen shape; the Steam Deck fills its 1280x800 screen). Surfaces are repainted at
  up to 512x512 and props may use ~500 triangles: every building face, ground floors, interiors and vending machines are done; furniture, street
  surfaces and walls, stalls and vehicle skins are next. The cockpit was redone in the clean style on 30 Nov and is
  a 3D model with live screens since 3 Dec.
- Ground floors: every building's street-facing bottom storey is dressed as street life (groundfloor.gd): shopfronts,
  noodle bars, boutiques and glass lobbies downtown, clinics and capsule hotels, roller shutters (some half up),
  loading bays at the docks, doors to stairs, with piers, fascia sign bands of invented glyphs, awnings, canopies,
  steps and lit pictogram boxes. About half are lit. Tallow Ward's faces are filled round its existing shops.
- Test kit: a CHEATS app on the phone (credits, debt, food and energy, deliveries, combat jobs, warp to the map
  waypoint; switches for infinite ammo, infinite boost, an invincible aircraft and no hunger or fatigue; practice
  targets that appear once you are flying). Switches are saved.
- Sound: music from the user's own tracks (Suno), by place: home, driving (a shuffled station of three),
  combat, and the menu track for screens out on the street. On foot outdoors and flight-only music have no
  tracks yet. Sound effects (stand-ins from Kenney's free CC0 packs): menus, footsteps by surface, the guns,
  hits, blasts, missiles and flares, car doors and an engine loop for whatever the player drives; rain and a city hum
  (OpenGameArt CC0) mixed for open air, under the deck, indoors and in a vehicle. A title screen opens the game; settings live on the phone.
- Atmosphere effects (vfx.gd): rain-wet streets that mirror lamps and neon as streaks (dry under the
  Crown's deck, where the rain also stops), steam from vents, noodle bars and rooftop stacks, a few
  failing or colour-shifting neon signs, blinking beacons and aircraft strobes, holograms (a turning
  figure over the Crown plaza, a glyph banner on the Spire, a koi over a night market, a brand emblem
  over the harbour), searchlights sweeping the clouds, spray behind fast cars, thruster glow and
  downwash under the hover craft, and a faint screen finish (edge fringe, vignette, a soft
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
- Vending machines everywhere in the city are the user's three models (two drinks machines and a hot-food
  machine) in nine colourways, repainted with invented drinks, dishes and posters (no real brands).
- Gamepad support alongside keyboard and mouse: analog stick and trigger driving, right-stick look,
  menus and poker playable with the pad alone, and prompts that show pad button names while a pad is in use.
- Game feel (17 Dec 2026): crashes and hard landings knock the camera, rumble the pad and make a sound by how hard
  they were; a slide and open ground rumble lightly; guns, blasts and getting hurt are felt; the chase camera widens
  with speed. CONTROLLER RUMBLE and CAMERA SHAKE can be switched off in SETTINGS.
- Road sound (17 Dec 2026): tyres squeal through a drift, louder the wider the angle; passing traffic is heard, its
  engines rising and falling as it goes by; thunder follows the lightning, seconds later the further off it struck;
  rooms have a quiet hum of their own under the rain on the glass.
- Computer poker: five-card draw (Jacks or Better) for credits, bets of 5 to 50.
- Nineteen drivable vehicles parked around the ward: thirteen ground vehicles (supercar, saloon, city pod, pickup,
  courier van, off-roader, muscle coupe, shuttle bus, buggy, motorcycle, the LANCE track car, the STRIX coupe and the
  MARSHAL sport saloon) and six aircraft (HALCYON, PETREL, ARCLIGHT, HALBERD, SCYTHE, HARROW). They are free and
  always there for now; fuel is not modelled, and only the aircraft carry hull damage (air combat). Act 1 adds a
  twentieth, the DREGS, a junk car bought from Miren's garage.
- Street people (the user's bought Ink Ribbon character pack) walk and stand about in Tallow Ward, the old city,
  downtown, Kiln Stack, the Saltflats and Southshore. The original girl is in the penthouse, standing by the bed.
- A hover car (HALCYON) outside the apartment: rolls on four thruster pods, which fold flat
  to lift off; hover flight, rooftop landings, cockpit and chase views, flight HUD.

- Drifting: ground cars slide when the handbrake (Space) breaks the tyres loose, with tyre
  marks, smoke and a drift score. Each vehicle slides differently; the motorcycle does not.

- The island: Tallow Ward is now one district of an island about 500 m across, ringed by a
  seawall and open sea. Districts: the Crown (downtown towers around the 270 m Spire),
  housing blocks, the docks (sheds, containers, cranes, piers), and a stepped arcology.
  23 building faces. (Drop points, terminals, markets, pads and homes outside the ward came later.)
- Sky and weather: smog-lit night sky with a ringed planet, moon, drifting cloud, lightning
  and rain; air traffic in fixed lanes; haze that thins as you climb.
- The hover car can fly anywhere over the island and sea (ceiling 600 m, airspace limit
  3,000 m from the centre since 4 Dec 2026: open sea for boats and scale) and set down on the water.
- The mainland (4 Dec 2026): the far megacity east across the water is real low-detail geometry 4-5.7 km out,
  past the airspace limit (a backdrop you never reach); the painted one on the sky fades out as you climb. Distance
  detail: small parts drop past ~420 m, the rest past ~950 m, buildings and roads always stay.
- A stand-in player body with a third-person camera (C switches to first person): idle, walk, run (Shift)
  and a running jump (Space).
- Two more vehicles south of the apartment: PETREL, a tilt-wing flyer, and LANCE, an
  open-wheel track car.

- Home is now a penthouse on Harbour Tower on the east coast: glass wall onto the sea, balcony,
  landing pad with the hover car, kitchen (cheap meals), bed, computer, courier uplink. A lift
  goes to the street below and a tube to Tallow Ward.
- The loop: take a contract (three on the computer's JOBS screen, or a random one from any amber
  terminal), carry it across the island, beat the express clock for +50%, get paid. 22 drop
  points at the time (33 by 29 Nov, more since in the new districts), three of them reachable only by
  air. Deliveries raise your rank (five ranks, +15% fees
  each). Money goes on rent, food and instalments on the lease; paying off 4,000 cr ends the rent.
- Atmosphere pass: glowing kerb lines per district, a lit coastline, rooftop clutter and neon,
  twice the street lamps, hover traffic threading the streets, a far city across the water.
- A phone (Tab or D-pad up, on foot or at the controls of a vehicle; time stops while it is up): a slim handset that
  slides up over the game. Its GARAGE app lists every vehicle with its distance and has any of them delivered to the
  nearest street, free for now. JOBS, MAP, HOMES, ARMS, FISH, TIPS, SETTINGS, CHEATS, MESSAGES (texts and contacts)
  and BANK (wallet and bank, fines) came later.
- An elevated expressway: a 1.7 km ring on pylons just offshore, 14 m up, four lanes at first (a 3+3 highway since
  30 Nov, joined by the highways to the Saltflats, Kiln Stack and Southshore), lit, with a cable-stayed bridge across
  the harbour mouth. Four slip roads climb
  to it from coastal streets (north, east, south, west) and merge alongside. Ground cars
  climb, pitch and drift on it; a car that goes into the sea is salvaged back to the road.
- The Crown's upper level: downtown is layered. A second street level 12 m up threads between the
  towers round the Spire (three loops and two spurs, thirteen raised streets), with two ramps up from
  the street, lift booths, railings, lamps, kiosks and a feature plaza beside the Spire on a podium
  where a tower stood. Under it the streets are a covered under-city: wet road, columns, ribs, pipes,
  warm lamps slung low and neon on the tower bases. Eight landing pads hang off the towers between
  28 m and 145 m; two have lifts down to the deck, four are air-only drop points, and two more drop
  points are on the deck.
- Air combat, opt-in: the aircraft (two at the time, six now) have a second flight mode, JET (arcade jet-fighter
  flight for a pad: bank and pull, triggers for speed, bumpers for rudder, a boost), and carry a cannon, homing
  missiles and decoy flares. Unmanned machines (TICK drones, VANE interceptors, the CARAPACE gunship)
  appear for a combat contract, Law heat while you fly high (see Air combat below), or the test hook.

- Tutorial tips: the first time you can use something (a terminal, a car, an aircraft off the ground, JET mode,
  the phone), a card slides in with what it is for and its controls for the keyboard or the pad; on a pad a small
  controller map lights the buttons. Use the control or read it for a few seconds and it is logged for good. The
  phone's TIPS app lists the logged tips, shows any again, switches new tips off or resets them.
  Guns on foot, fights, melee and pest control have their tips too.
- Gestures and smoking: the hero sits, types, lies down, eats, leans on rails, stretches and looks around.
  Cigarettes come from 13 machines (ward, tower lobby, markets) and are smoked on foot; they change no stats.

## Interface
Reference points for the HUD and tips. Breath of the Wild and Ghost of Tsushima: the control appears at the thing,
when it can be used, not in a front-loaded tutorial. Death Stranding: tips are logged and can be read again later.
Signalis: retro-tech panels, but low-resolution text tires the eye, so LOWLIGHT draws text sharp at window
resolution (the world itself is a clean picture now, not pixel art). Metal Gear Solid's codec: framed panels and a CRT finish carry the period.
Cyberpunk 2077: angular frames suit the genre, but a HUD that shows everything at once is noise; ours shows one card
at a time and only when it applies. Xbox accessibility guidance: say what a control does as well as which button.
A button letter alone is hard to find on a pad, so pad cards also show where the button is. Our own rules: the
computer and phone palette (Exosuit Command Deck), chamfered panels, one accent per state (amber new, green
learned, cyan replayed), no flashes, never more than one card.

## Air combat
Machines in the air come only when asked for, or when the Law is after you: with Law heat 2 or more while you fly
high, machines come after you (heat.gd). Otherwise a combat contract on JOBS
names a fight off the coast (a drone swarm, a pair of interceptors, a gunship with escorts, unlocked
in turn by contracts won) and pays more than courier work, with repair bills as the risk. Fly an
aircraft to the marker, switch to JET, clear the sky. In the air, targets are machines; rounds stop
harmlessly on the city. Losing is never game over: the craft is
disabled, falls, and is towed to the penthouse pad and patched up for a fee, and the contract
fails. Landing on any pad rearms for free and mends the hull for credits. Feel goals: readable
fights at speed (big target boxes, a lead pipper, one clear warning at a time), energy that
matters lightly (climbs and hard pulls bleed speed, dives build it), enemies that fly by the same
rules as the player and miss like people do.

## Guns on foot
Ten invented guns, bought and chosen on the phone's ARMS app; the WREN 9 is free. Guns stay holstered indoors.
What there is to shoot: strays, feral street drones (gnat, magpie, ox) that are harmless and skittish, out for a PEST
CONTROL contract on JOBS (six sites, unlocked one by one, 90 to 420 cr) or as practice drones from the ARMS app; and,
since 1 Dec 2026, people. At heat 2 or more, Law officers or the Clinker crew come for you on foot, take cover and shoot
back. You have health; dying is a reprint. Street people can be shot (gore is in, GAMEPLAY.md): hurting them builds
Law heat, and gunfire scatters them. Unarmed, you can punch. The body plays pistol or rifle animations under the
aiming arms, and the hands grip the gun. Not in yet: ammo to buy (reserve ammo is unlimited), enemies in vehicles,
real death animations (a fall is a posed slump), street traffic that can be hurt.

## Patrol cars (5 Dec 2026, first step)
Corps run the Law. At Law heat 2 or more while you drive, their driverless BAILIFF units come after you: one at heat 2,
up to four at heat 5. They come on behind you out of sight, follow the way you drove and cut straight at you once
close. Outrun them or break the line of sight and they stop coming; the heat then cools. Stop with one beside you for
four seconds and you are busted: a fine of 150 cr a heat level, the heat cleared. Ramming one adds heat. While you
drive only cars come; on foot, squads come on foot instead (Guns on foot, above).
Still to come: gang cars for Street heat, the tow drone, spotter drones,
EMP, road barriers, traffic lights turning, your bounty on the holograms.

## Housing
Bought homes sit beside the Harbour Tower lease. Eighteen interiors (a coffin
pod, Unit 4-C, a studio, a one-bed, a two-bed, a loft over a shop, a dock shed,
a corporate suite, a duplex, a high-rise, Skyhold with a pool and pad, a windowless
den, a grow-light vat house, a squat, a hostel bunk, a houseboat, a cliff villa,
and an executive floor), and eight more since (26 in all, listings.gd: homes on Kiln Stack and the Saltflats, three
tower penthouses), each have a price and a door on a real street, the Crown
deck, or the Heights shore. The door teleports you in; the place is not carved
into the building. You can look around before you buy. Buying spends credits.
Owned homes, which one is home, the furniture, shop tokens, and the light mood
are in the save. Setting a home makes you wake there when you pass out, and
when you load.

The home computer's HOMES module and the phone's HOMES app open the same
listings board. E buys the place empty. F (or the second plate by the door)
buys it furnished, at a premium of about 40% of the furniture's price. A
furnished home keeps the show dressing; an empty one is stripped. Inside a
home you own, a plate by the door starts decorate mode. Pieces snap to a
quarter-metre grid, to walls, and onto tables and shelves. The ghost is green
when the piece fits. Sell a piece back for half. Chairs and sofas can be sat
on, screens can be watched, catalogue beds sleep, and a fridge or food printer
sells a cheap meal. Notes, terminals, and a few other objects are readable
with E.

Every listing is dressed by hand, as if the last resident left in a hurry.
The pieces sit on measured spots. Nothing is scattered into a free cell, and
the doorway and a path in from it stay clear. Each home has several readable
things (a note, a terminal, a notice, a bag, a shrine, a poster) that say who
was there. Small things (mugs, chips, bottles, figures, pets) are their own
catalogue category and prefer a surface. Neon flickers, fans spin, fish move,
screens change, and those lights are pushed into the room, capped so one
interior does not spend the whole light budget.

Windows are a stacked view of the city, shifted a little as you move, with
rain on the glass. Which picture you get depends on the door: a low street,
the docks, the Crown, the Heights hillside, or a sky-high deck. The sill plate
opens and closes the blinds. A lamp plate by the door cycles the room through
neon, warm, blackout, and party. Blackout kills the built-in lights and leaves
anything you placed, and the dark show homes keep a lantern or a screen so a
visit is not pitch black. Homes play the `home` music over a quiet room hum (17 Dec)
yet. If a node named Ambience appears and has `room(id, mood, service)`,
entering and changing the lights will call it.

In decorate mode, G buys a finish for one surface of one room: concrete, tile,
chrome, graffiti, padding, wood, holo, carpet, grating, marble, on the floor,
a wall, or the ceiling. T tints the piece you are placing (neon, upholstery,
metal) without adding a catalogue entry. The board shows a comfort score
against what that lease ought to look like. Sleeping in a home that meets it
slows hunger the next day and adds a little to delivery fees. A bare luxury
flat does not.

A robot pet or a cat, once placed, walks the room, sits on chairs, and comes
over when you walk in. E on an aquarium changes the fish.

Twenty-two trophies stay locked until you earn them: delivery receipts and
rank plaques, poker chips, drift cups, and souvenirs from the Spire, the
docks, the Crown, the arcology, and the Heights. They place for free.

Two stalls sell furniture at the same price as the catalogue. Buying there
pays for one placement. Selling a rare puts that single copy back on the stall.

Sleeping bills the home you are in, if you own it. If you are in the street
or back in the penthouse but a purchased home is set as home, that home's
service fee is the bill, not the penthouse rent. With no purchased home set,
the penthouse rent applies until the lease is paid off, and then the night is
free.

## Next steps, in order
1. Finish the 512 repaint and reshaping: furniture, wall screens and posters, street surfaces and walls,
   stalls and markets, roofs, vehicle skins, signs, terrain.
2. Sound effects: in (menus, feet, guns, engines, rain, city hum); tyres, traffic, thunder and a room hum indoors since 17 Dec; still to come: sounds for things in a room.
3. Tune by hand: jet controls, combat difficulty, gun feel and aim assist.
4. Guns, next: ammo to buy, enemies in vehicles, real death animations.
5. Shop interiors and an inventory: buy goods low, sell high between vendors.
6. A bonus for each owned home; owning a business: buy a stall, stock it, collect income overnight.
7. People: the seven named characters of Act 1, their daily rounds, the talk ring, MESSAGES, dates and Act 1 itself
   are in (.claude/rules/story.md). Still to come: crew (HIRE is a stub), partners and jealousy, word spreading
   (GAMEPLAY.md build plan), a debt collector.
8. Give the other districts more to do; names on the HUD as you cross between districts.
9. Traffic on city streets and the boulevard.

## Open questions
- Final title: DUSKRUN was chosen on 30 Nov (GAMEPLAY.md), then the user scrapped the rename on 3 Dec: the code, the
  repo and the title screen stay LOWLIGHT (working title). Whether DUSKRUN or the city name Dusk survive is not settled.
- First person or third person as the main view?

Settled since: combat and crime (GAMEPLAY.md: violence against people is in, gore allowed, civilians and street traffic
can be hurt; street people can be shot now, traffic not yet), the story (a three-act spine plus an open sandbox),
always night (user, 30 Nov 2026: the clock still runs), and the screen shape (the 3D view fills any window; menus are
laid out for 1280x960 and centre in it).
