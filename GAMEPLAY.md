# LOWLIGHT - gameplay blueprint (30 Nov 2026)

Worked out with the user in a design exercise, working backwards from feeling to systems (MDA, nested loops, economy
map). Status: agreed direction, partly built since 1 Dec 2026 ("Build order" and the people "Build plan" below say
what is in). DESIGN.md describes what is built; where it and this file differ, this file is the direction for new work.

## Decisions
- Violence is in, against people too, and gore is allowed. Civilians and street traffic can be hurt (user, 30 Nov
  2026); hurting them builds Law heat.
- Start in the slums, at the water: a squat on Kiln Stack's natural west shore (the rubble bank under the stack),
  so the climb is literally upward and the sea is on the doorstep. The biggest penthouse is an end goal (built 1 Dec:
  NEW GAME starts in the squat; the Harbour Tower lease comes later).
- Fishing is in: a street-tier way to eat and earn (sell the catch at the fish markets), and a calm verb between jobs.
- Interiors: the user grades them F (boxes; good ideas, bad execution). Backlog.
- Story: a main spine in three acts plus an open sandbox. Chapters unlock by how far you have risen, not by time.
  Relationships carry side stories.
- Death: REPRINT. Your consciousness chip is printed into a new body at a clinic. You lose carried cash and cargo, the
  job fails, and you pay for the body. Body quality is a tier. A difficulty setting scales the losses.
- Day: about 24 real minutes (from 9.5). No hard 02:00 cutoff; fatigue pushes you to bed.
- Racing and drifting: a side activity, not a career, but with its own reputation (racing rep, separate from the three
  factions) that unlocks special vehicles, garages and access (user, 30 Nov 2026). Driving skill runs through everything else.
- Garages are in for sure: places you own to keep, repair and tune your vehicles; racing rep opens the special ones.
- Always night: the city never sees day (user, 30 Nov 2026). The clock still runs (shops, rounds, rent, overnight).
- Losing property: raids damage or shut a business for some days and impound vehicles (pay to recover). Outright
  seizure only at extreme debt or heat.
- People and interactions: designed with the user on 30 Nov 2026 (the last section of this file). Partly built.
- Title and city (user, 30 Nov 2026): the game was to be DUSKRUN (one word), the city Dusk, and "the run" what you do
  there (racing rep can be your standing on the run). The user scrapped the rename on 3 Dec: the code and the repo stay
  LOWLIGHT, and so does the title screen. Whether DUSKRUN or Dusk survive as names is not settled.
- Open: more factions later, first or third person.

## 1. Fantasy and feelings
Fantasy: you carve your own path from the slums to the upper echelons, on whichever side of the law you choose.
Feelings, ranked: (1) the rise: scrappy to powerful, junk car to feared pilot; (2) skill in motion: driving, drifting,
threading hover traffic between towers; (3) the living city: dense, busy, nostalgic in look, modern in depth, size and
feel; (4) on your own terms: danger or service.
Must keep: driving into flying, drifting as a skill, the dense city, the look.
Screenshot moment: clear out enemies or cops in a jet, then land on your opulent multi-level glass penthouse balcony
over the sea at night, your crew there to meet you.

## 2. Arcs
| | Hour 1 | Hour 10 | The top (30+) |
|---|---|---|---|
| Where | Slum, on foot | Mid-city, a few properties | A hidden high-society tier |
| Moves | Feet, then a junk car (about an hour to get it) | A mastered car, first hover or jet | All cars, flying cars, elite aircraft |
| Money | Scraping by | Income starting to snowball | Businesses run themselves |
| People | First key contacts, met while getting the car | Crew, friends, partners forming | A tangle of loyalties, rivals and partners to manage |
| Feeling | Desperate, then ambitious | Competent, rising | Untouchable but entangled |
Hook: a life-changing break in the first hour turns certain destitution into relentless ambition. Chosen (user,
30 Nov 2026): THE CATCH. The other options, kept for reference:
- THE CATCH (chosen): fishing off the shore, you haul up a sealed case from a craft that went down in the night. A gang, a corp
  and the police all want it. Sell it, return it or use it: the first side you choose.
- REPRINTED: you die in the first minutes (a raid on the shore shacks) and wake in a cheap clinic body, owing for it.
  Teaches the reprint and gives you a debt and a grudge.
- THE FALL: a sky-tier flying car crashes into the sea by your shack and you pull the passenger out. They owe you a
  favour and a glimpse of the top; whoever wanted them dead now wants you.

## 3. Loops
- Moment (30 s to 3 min): take a job, move (drive, hover, jet, on foot), handle trouble (chase, fight, clock, fragile
  cargo), get paid by how well you did (speed, style, clean) plus reputation.
- Night: phone (offers, people, heat, bills), pick jobs by flavour, spend (food, repairs, upgrades, gear), see people,
  sleep and pay upkeep. Overnight: businesses pay, crew runs jobs, heat cools or a raid comes.
- Climb: earn, buy access (vehicle, licence, home in a higher tier, an introduction), a new tier of jobs and places
  opens, bigger stakes.

## Height is class
The city's layers are the class ladder (Kiln Stack already builds it: plan.gd SUMP 0, MIDLINE 14, SKYLINE 30).
- Street / Sump (slums, act 1): on foot, junk cars, survival needs bite.
- Decks / Midline (middle, act 2): the Crown's deck, Kiln's Midline, tower pads, hover craft. Gate: hover licence and
  a home on a deck.
- Sky tier / Skyline and above (elite, act 3): above the smog, flying cars, VIP work, a society the street never sees.
  Gate: sky clearance, elite reputation and an aircraft.
Every gate needs credits AND reputation AND an introduction from someone. Money alone never opens one.
Needs fade as you rise: hunger, fatigue and rent bite on the street; staff and partners handle them at the top.
Flying cars stay out of reach of the slums and the middle class.

## One verb, many flavours
Contract = verb x flavour x tier: the same mechanic with different fiction and a different reputation effect.
- Drive: mail courier, EMT, street racer, getaway or heist driver, drug run.
- Hover: VIP transport, police air unit, smuggling (gated by tier and licence).
- Jet: police interception, mercenary, bodyguard, assassination, heist escape.
- Water: fishing from the shore or a boat, smuggling by sea, salvage.
- On foot: foot courier, patrol or peacekeeper, bodyguard, selling, stealing, gambling, socialising.

## 4. Economy map
| Resource | Sources | Sinks | Opens |
|---|---|---|---|
| Credits | jobs, businesses, crew cuts, gambling, trade, fishing | upkeep, food, repairs, reprints, bribes, wages, gifts, gear | vehicles, homes, licences, upgrades |
| Reputation (per faction, plus racing) | jobs for that side, story choices | failures, betrayals, working for rivals | contracts, introductions, tier gates |
| Heat (Law, Street) | crimes; hitting gangs | time, hiding, bribes, lawyers | bad: raids, hunters, closed doors |
| Bond (per person) | time, favours, gifts, jobs for them | neglect, broken promises, siding with rivals | crew, partners, contacts, story chapters |
| Driver and pilot skill | the player's real skill, scored per run | crashes | style bonuses, elite races, VIP jobs |
| Body | the reprint bought | damage, death | toughness, stamina, status at the top |
| Needs | food, sleep | time, effort | strong on the street, fade upward |
Factions: the Law (police, corp security), the Street (gangs, the underworld), the Spire (high society, the ruling
corps). More rival gangs or corps can come later.
Businesses: noodle stall, garage or chop shop (also your own vehicle garages), nightclub, clinic, cab or hover-cab firm, black-market dealer, race
circuit.
Snowball brakes: upkeep grows with each property, crew wages, partners' rising expectations, status costs in the sky
tier, heat that scales with the size of the crime, elite money in deals and stakes rather than wages.
Heat: one pursuit system, two sides. Law heat from crimes (patrol cars, hover units, interceptors, gunship); Street
heat from lawful work against gangs (gang cars, bikes, hit squads). Five levels. Lose it by breaking line of sight,
hiding in a garage or home, climbing above the law's reach, or paying. It cools overnight; high heat at bedtime can
bring a raid.

## 5. Systems (verbs to functions)
Each system owns one thing; state lives in `Game` and the save; old saves must keep loading.
1. Contracts: offers from (day, faction reputation, tier, story); accept, resolve; pay = base x tier x run score x
   reputation bonus. Wraps the existing courier, combat and pest-control jobs as flavours.
2. Run scoring: speed, style (drift, near miss, flight lines), clean (no damage). Feeds pay and skill.
3. Reputation: a value per faction; gaining with one side costs a little with its rival.
4. Heat and pursuit: heat per side 0-5; pursuers by level and side; escape, overnight cooling, the raid roll.
5. People: one model for contacts, crew, friends, partners and gang members: bond, trust, role, faction, likes,
   rivals. Helping someone's rival costs trust; partners can be rivals of each other.
6. Crew: people in the crew role take overnight jobs for income and risk, draw wages, can back you in fights.
7. Property and business: homes (built) plus businesses: buy, stock, a manager, overnight income, raid damage.
8. Access and tiers: player tier, licences, clearance; `can_enter(zone)` and the gate checks.
9. Reprint: on death lose wallet cash (the bank is safe) and cargo, fail the job, pay by body tier, wake at a clinic.
10. Needs and time: the existing hunger and energy, the 24-minute day, needs weighted by tier.
11. Story director: acts and chapters as hand-built contracts with unlock conditions.
12. Difficulty: multipliers on reprint cost, heat aggression, losses and pay.
New basics this needs: a wallet and bank split; human enemies with AI on foot, in cars and in the air.

## Build order (proposed; status 16 Dec 2026)
1. Foundation: the contract framework, reputation, wallet and bank, reprint, the 24-minute day, the slum start. Built.
2. Pursuit: heat and ground pursuit (Law first), then hover and air pursuit; human enemies on foot. Built: squads on
   foot, the BAILIFF patrol cars, machines after you in the air; no enemies in vehicles yet.
3. People: the relationship model, contacts and introductions, tier gates and licences; Act 1 with the hook. Partly
   built: the cast, bond, trust and reputation, the talk ring, Act 1 (see the people build plan); no tier gates or
   licences.
4. Ownership: businesses, crew overnight jobs, raids, impound. Only the raid is in (high heat at bedtime takes half
   the wallet).
5. The top: the sky tier, Acts 2 and 3, status costs, partners' storylines, racing side events. Not started.
Alongside: the texture repaint, the interior rework, sound effects.

## 6. Stress test (what to watch)
- A min-maxer grinds the best-paying job: vary offers, cool down repeats, scale pay by tier; crime grinding raises heat.
- An AFK sleeper farms overnight income: businesses need restocking and visits; heat brings raids.
- A pure racer never takes faction work: racing rep buys special vehicles and racing access, but not the tier gates.
  Intended.
- A double agent works for every side: rival penalties make everyone trust him less. Intended: the tangled web.
- A rich player ignores death: reprint cost scales with body tier; upkeep keeps money meaningful.
- A story rusher: chapters gate on the rise, so the story paces itself.

## People and interactions (designed 30 Nov 2026)
Worked through with the user step by step. Status: agreed design, partly built (the build plan at the end says
which chunks). Replaces the "starting direction" that stood here. On-foot combat was not usable on 30 Nov (user), so
nothing here was made to depend on it: THREATEN works on who the person is, never on a drawn gun. On-foot combat was
rebuilt on 1 Dec (.claude/rules/combat.md); fights that start from a conversation are still not built.

### The cast (Act 1, Kiln Stack's west shore and the Kiln Sump)
Seven named people. The hook is THE CATCH: the case's three buyers are Veya (Street), Pike (Law) and Keel Corp through
Ferro (the Spire); Tally brokers whichever you choose.
| Who | Role | Lives | Daily round (clock hours; the city is always night) | Side |
|---|---|---|---|---|
| NELL HARROW, 60s | fisher who takes you in | shack on the rubble bank; your squat is next door | 05-09 nets on the shore, 09-12 sells at the night market, afternoon mends gear at home, 19-21 noodle bar, early to bed | none |
| TALLY | fixer: buys, sells, brokers jobs | back booth of the Kiln Night Market's noodle bar | sleeps by day, 18-04 holds court at the booth | everyone |
| VEYA RANDT | lieutenant of the CLINKER crew (the Sump gang) | the crew's tenement in the Sump | days at the crew's garage on the outer streets, evenings collecting from the market stalls, late at the tenement | Street |
| SGT. IMOGEN PIKE | beat cop, secretly bent (takes Clinker money, skims Roan's runs) | a flat on the Midline | shift 14-02 walking the Sump and the causeway, a break at a vending row | Law |
| DR. GUS FERRO | back-room clinic doctor; your reprints wake here | clinic in the Sump | open all hours, sleeps 06-11 in the back | ex-Keel Corp (the Spire) |
| MIREN | love interest: mechanic and street racer | room over a garage on Kiln's outer streets | garage by day, races the Kiln Loop late some nights | Street-leaning |
| ROAN SHALE | love interest: boat runner (Tally's cargo by sea, under the causeway) | a moored boat off Kiln East Quay | sleeps till noon, mends the boat in the afternoon, runs 22-04 | Street-leaning |
The player picks between the two love interests (or tangles with both). Miren pulls toward cars and the street, Roan
toward the sea.
Links at the start: Nell half-raised Miren (family); Ferro owes Nell his life (owes); Veya and Miren are exes (ex);
Veya wants Miren driving for the crew; Pike leans on Tally (informant) and Tally sells to Pike and Veya; Roan runs for
Tally (boss); Pike skims Roan (one of the ways you find out she is bent); Ferro still takes Keel Corp's calls; Miren and
Roan know each other through Tally and the Loop (friend).
Act 1 in a line: you haul the case up in Nell's nets, Nell hides you, Tally offers to broker it, the three buyers come
to you, you choose; the money buys your first junk car from Miren's garage (the hour-1 car), and the side you chose
is your first reputation.

### The talk ring
The use button on a person opens a ring of up to seven actions (D-pad or a stick flick to pick, A to choose, B to
leave; keys through `Game.prompt_key`). Time stops while the ring or a conversation is up, as with the phone. An
action shows only where it makes sense for that person and how close you are.
| Action | Shows when | Does |
|---|---|---|
| TALK | always | their next line: a story beat, gossip, a hint about someone. New lines once a day; the first talk of the day is +2 bond |
| JOB | they give work | their contract in their side's flavour; pays reputation with that side |
| GIVE | always | a gift or cash. Liked: bond up; hated: bond down. Cash to Pike or Veya is a bribe and cools heat |
| ASK | bond Friend (40) | spends a favour: Nell a meal or a bed, Ferro a cheap patch-up, Pike drops Law heat, Veya drops Street heat or sends backup, Tally an introduction, Miren a loaner car, Roan a ride by sea |
| HIRE | trust 50 and willing | joins the crew (or a retainer, below) |
| DATE | a love interest at bond Close (60) | set a time and place; it goes into MESSAGES |
| THREATEN | always, not to a cop on shift | cash or information out of the weak-willed (trait `nerve`); -20 bond; it is a deed (witnesses pass it on) and can start a fight once on-foot combat works |
Conversations: one to four short written lines, then two or three replies. No voice. Replies do not show their effect:
the player reads the person and learns their likes as they go.

### Bond, trust and reputation
- Bond (per person, -100..100): how much they like you. Words: Enemy (-40 and under: they act against you, e.g. tip off
  the Law, send a crew), Hostile, Cold, Stranger (0), Known (20), Friend (40: ASK), Close (60: DATE for love
  interests), Devoted (80: partner, after their ask scene).
- Trust (per person, 0..100): whether they believe you keep your word. Words: Wary, Fair, Solid. HIRE needs 50.
- Reputation (per side: Law, Street, Spire, -100..100; racing rep is its own, earned on the track, and Miren's races
  feed it): what the side thinks of you. A job for a side gives rep with
  it and costs its rival a third as much. Small personal acts tip a person's side a little (bribing Pike nudges Law).
- Shown as words, never numbers: on the MESSAGES contact card and the BANK/STATUS reputation line.
| Bond | | Trust | |
|---|---|---|---|
| first talk of the day | +2 | finish their job | +5 |
| liked gift | +4..+8 (half if the same within a week) | turn up to a date or meet | +5 |
| hated gift | -5 | keep a secret they told you | +10 |
| a good reply | +1..+3 | fail their job | -10 |
| their job done well | +3 | miss a date | -15 |
| THREATEN | -20 | caught lying | -20 |
| no contact 5+ days | -1 a day, not below the tier reached | help their rival | -5..-15 |
Favours: one per 20 bond over 40, refilled weekly.

### MESSAGES, the relationship hub (phone app, D-pad only)
- INBOX: threads, newest first, unread dot. A text arriving in play gives a soft blip and a one-line pager strip on the
  HUD (also in vehicles). The phone stops time, so replying costs nothing.
- THREAD: their texts; where they want an answer, two or three replies, moving bond and trust as in person at half
  strength.
- PEOPLE: a card per contact: name, role, side, bond and trust words, likes found out, links found out, where they are
  now (Friend and up). From a card: MEET (propose a time and place) and MARK (waypoint to them now).
- You get a number the first time you TALK in person.
- Kinds: chat (replies), job (ACCEPT / DECLINE), invite (accepting sets a reminder and a waypoint; not turning up costs
  trust), favour asked (yes becomes a job; no costs bond, or trust if you owe them), word got round (reply to smooth it
  over or make it worse), tip-off (information; acting on Pike's is how you can find out she is bent).
- Ignored texts: invites and favours expire with a small hit; chat just goes stale.

### How word spreads
- Anything that matters is a deed: kind, who it touched, where, when, who saw it (e.g. helped Nell, hurt a Clinker,
  out with Miren, gave the case to Pike, broke a promise to Roan).
- Seen: named people within about 25 m with line of sight take the full effect at once. Street crowds do not remember
  faces; they move the side's reputation and heat.
- Heard: overnight, each deed travels one hop along every link, at half strength per hop, two hops at most. Friends
  and family pass it on straight; rivals hear it upside down (helping Veya earns his friends' trust and costs it on
  Pike's side). Link kinds: family, friend, ex, partner, rival, boss, informant, owes.
- Tally is the leak: what Tally hears reaches everyone he knows the next day unless you pay him to sit on it.
- Keeping it quiet: pay a witness (GIVE), call in a favour (ASK), or scare them (THREATEN, itself a deed).
- You find out from "word got round" texts the next day and from what people say when you next TALK.

### Partners and jealousy
- Ladder: Stranger, flirting (one date), seeing (three dates, bond 60), partner (bond 80, trust 50 and their ask
  scene). More than one at once is allowed: the tangle.
- Each love interest has a jealousy trait 0..1: Miren 0.8 (wants it to be just you two), Roan 0.3 (easy-going, but a
  lie costs him double trust).
- A partner who learns of a romantic deed with someone else (seen or heard) loses trust 30 x jealousy and bond
  20 x jealousy, and texts a confrontation: lie (nothing now; caught lying, -20 trust, if proof reaches them later),
  come clean (a smaller loss; with low jealousy or high trust they may offer an open arrangement, after which only
  breaking its rules hurts), or end it.
- Expectations: a partner wants a date or meet every few days; the gap shortens as you rise (status costs at the
  top). Missing it costs bond.
- Breakup at trust under 20, or bond under 40 while partners: they become an ex at -30 bond, and an ex can turn rival
  to your new partner.
- A partner can move into your home if it has room: they live there, keep a round from it and split the rent.
- What a partner gives: their story chapters, one free favour a week, and they are there to meet you on the balcony
  in the screenshot moment.

### Crew
- Crew work for you: bond Friend, trust 50 and willing; a daily wage; skills drive, fly, sea, fight, talk (1-5). Act 1:
  Miren (drive 4), Roan (sea 4, talk 2), Clinker juniors once Veya likes you. After Act 1, named characters plus
  generic recruits made from the street people (generated name and skills, saved by seed).
- Retainers stay where they are for a weekly fee: Pike (Law heat -1 a night and tip-offs; exposing her ends it), Ferro
  (cheaper reprints, free patch-ups). Tally and Nell never sign on.
- Size: Act 1 up to 2, Act 2 up to 5, Act 3 up to 10.
- Overnight jobs: before bed, on the phone, give a crew member a contract. Skill against the job's risk decides it:
  a cut, hurt (out for days), arrested (bail, or Pike's favour) or dead. A dead crew member can be reprinted if you pay
  within a day; otherwise they are gone. Fight backup comes with working on-foot combat.
- Losing them: they quit (unpaid wages, too many risky jobs running, bond under Known; a text and gone), get poached (a
  rival offers more, e.g. Veya for Miren; a text and a chance to match), clash (your deeds against their side drain
  trust), or betray you (trust under 20 plus someone's bribe: they sell you out and a Law tip brings a raid; a deed that
  spreads).

### Data model
Static data in a new `scripts/cast.gd` (no `class_name`; preload). Per person: `id`, `name`, `role`, `side` (law,
street, spire, none), `home` (district and spot), `round` ([[from hour, to hour, place id, activity], ...]), `likes` /
`hates` (gift tags), `traits` (`jealousy`, `nerve`, `romance`, `hire` (crew, retainer or none), `skills`), `links`
({other id: kind}), `favours` (what ASK gives), `start` (bond, trust), `look` (people.gd body, outfit, head, face, fixed).
Places are ids in a `PLACES` table resolved to points on Kiln once the world is built (so a moved stall does not break
a round). Lines in `scripts/lines/<id>.gd`: nodes of text with replies, each reply with `needs` and `effects` (bond,
trust, rep, flags, deed, next node).
State in `Game.social` (saved under "social"; a save without it loads a fresh one built from cast.gd's `start`; an
unknown id is dropped, a new cast member is added with its defaults; old saves keep loading):
```
social = {
  "v": 1,
  "people": {id: {"bond", "trust", "met", "number", "state" (none|flirting|seeing|partner|ex), "open", "dates",
             "last_talk", "last_contact", "favours_used", "favour_week", "gifts" {tag: day}, "known_likes" [],
             "known_links" [], "lines" [seen node ids], "flags" {},
             "crew" {"kind" (crew|retainer), "wage", "since", "hurt_until", "dead_day", "job"},
             "lives_with_you", "seed" (generic recruits only)}},
  "rep": {"law": 0, "street": 0, "spire": 0, "racing": 0},
  "deeds": [{"n", "kind", "who", "day", "at" [x, z], "seen" [ids], "heard" {id: hops}, "hushed" [ids], "romance"}],
  "texts": [{"n", "from", "day", "min", "kind", "key", "replies", "answered", "expires", "read"}],
  "meets": [{"with", "day", "min", "place", "kind" (date|meet)}],
  "story": {"catch": "" (veya|pike|keel), ...},
  "next": 1
}
```
Deeds older than 14 days and answered texts older than 30 are pruned on sleep. Runtime (not saved): a new
`scripts/cast_sim.gd` as `world.cast` (the name `people` is taken by the street bodies) places the seven by their
rounds (teleported while unseen, walking when the player is near), runs witnesses, the overnight spread, expectations,
favour refills and crew jobs; `scripts/talk.gd` draws the ring and conversations in the computer's palette;
MESSAGES is the phone's `mail` app.

### Build plan
Each chunk is one push with tests and pictures. Chunks 1-5 can start now; 6-8 wait on Foundation (contracts, wallet,
slum start), heat, reprint and working on-foot combat (GAMEPLAY build order 1-2).
Status 16 Dec 2026 (.claude/rules/story.md): 1-3 built. In part: 4 (MESSAGES lists the cast's texts and dates; no
people cards, MEET, MARK or pager strip), 6 (ASK, JOB, THREATEN; HIRE is a stub, no crew or retainers), 7 (a date
moves them to flirting, then seeing; no partners or jealousy yet) and 8 (THE CATCH, from the nets to the junk car).
5 not started: the save has a place for deeds, but nothing records or spreads them.
1. State: cast.gd with the seven, `Game.social` with save and load, defaults, a headless test (old save loads, save
   round trip, new member added). No visuals. Small.
2. The cast in the world: the seven at their round spots on Kiln with fixed looks, moving by the clock, MAP marks for
   people you know. Pictures of each at home and on their round.
3. Talk ring and conversations: interactable metas, the ring, the line box, the effects engine, TALK and GIVE, a few
   lines each, a small gift list sold at market stalls, tips for the ring and conversations (TIPS AUDIT OK).
4. MESSAGES: inbox, thread, people cards, the HUD pager strip, MEET and MARK, invites and expiry.
5. Deeds and gossip: the deed log, witnesses, the overnight spread over links, rivals upside down, Tally's leak,
   hushing, "word got round" texts.
6. ASK, JOB, HIRE, THREATEN: favours, jobs with a giver (wrapping the contract framework), crew and retainers, wages,
   overnight crew jobs, quitting, poaching and betrayal.
7. Dating and partners: date scenes (noodle bar, watching a Loop race, Roan's boat at night), the ladder, jealousy,
   open arrangements, expectations, breakups, moving in.
8. Act 1: The Catch written for all seven, the three buyers' branches, Pike's secret and the ways to find it out.
