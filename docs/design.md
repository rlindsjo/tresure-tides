# Treasure Tides: Game Design

Exported from the master design doc on 2026-12-05. If this file and the online doc disagree, ask the owner which one is current. Changes agreed with the owner are made here and recorded in `decisions.md`.

## Overview

Treasure Tides is a cartoon pirate game for phones, tablets, web and desktop: short voyages against AI captains earn loot that grows a home harbour between sessions. A session lasts 2 to 15 minutes, and nothing ever sinks.

**Pillars**

- **Quick to play:** a voyage takes 5, 10 or 15 minutes, the player's choice; a harbour visit 30 seconds to 2 minutes.
- **Light strategy over reflexes:** tap where to sail and what to target; choices matter more than aim.
- **Rivals with character:** AI captains with personalities players recognise and talk about.
- **Friendly chaos:** paint shots, fouled sails and dropped cargo instead of sinking ships.
- **Generous, not grindy:** short timers, no energy systems, no paid speed-ups.

**Audience:** casual players aged 8 and up, playing in short breaks; family friendly.

**Platforms:** iOS and Android with touch, web browser, and Windows, macOS and Linux with mouse, all from one Godot 4 GDScript codebase.

**Not in version 1:** multiplayer, monetisation, 3D, a story campaign, accounts or cloud saves.

## Core loops

Voyages earn loot, the harbour turns loot into better ships and new voyage options, and those make the next voyage more varied. Only loot brought back to your home dock counts, so every voyage asks: push for more, or sail home and bank it?

```mermaid
flowchart LR
  subgraph Harbour["Harbour visit · up to 2 min"]
    A[Collect production] --> B[Upgrade and refit] --> C[Pick a sea chart]
  end
  subgraph Voyage["Voyage · 5, 10 or 15 min"]
    D[Explore and collect] --> E{Bank now?}
    E -- "no, keep sailing" --> D
    E -- yes --> F[Sail home and bank]
    F -- "time left" --> D
    F -- "time up" --> G[Voyage ends]
  end
  C -- "set sail" --> D
  G -- loot --> A
```

Cargo still on board can be lost to paint shots, but every trip home costs time: that trade-off is the heart of a voyage.

**Harbour visit (30 seconds to 2 minutes)**

1. Collect what buildings produced since the last visit.
2. Spend on an upgrade, a new building or a ship refit.
3. Pick one of the offered sea charts and set sail.

**Voyage (5, 10 or 15 minutes)**

1. Start at your home dock in one corner of a fog-covered archipelago, with 2 or 3 rival captains in the other corners.
2. Sail to reveal islands; collect floating crates, salvage wrecks, dig up treasure.
3. Claim harbour islands with your flag for income while you hold them.
4. Run a safe harbour that merchant ships trade at, or raid merchants and rivals with paint shots for their cargo.
5. Sail home to bank cargo. The voyage ends when its timer runs out.
6. Everyone keeps what they banked; placement adds a bonus.

## Voyage design

A voyage is a race for the most value banked when time runs out, in one of three timed modes chosen on the sea chart. All numbers below are starting points for balancing.

| Mode | Length | Expected to favour |
| --- | --- | --- |
| Sprint | 5 min | Raiding: quick cargo, little time for trade to build up |
| Standard | 10 min | A mix of raiding and trade |
| Long haul | 15 min | Safe harbours: trade income compounds |

**Map**

- Generated from a seed: 48 x 30 tiles for 3 captains up to 64 x 40 for 4, at 64 px per tile. That is about 6 to 11 screens at 1280 x 720.
- 10 to 16 islands, one home dock per corner.
- Fog of war, cleared by each ship's vision octagon of apothem 5.5 tiles (flat sides facing up, down, left and right; the same shape for fog and rival visibility) (the lighthouse adds 1 to 2).
- A minimap in one corner; tap or drag it to move the view there; Recentre returns to your ship.
- Every generated map is validated: all islands reachable, and each home dock within 15% of the others' distance to loot.

**Ships** (each captain starts with one sloop and may buy more during a voyage, up to a fleet of 3: see Fleet below)

| Ship | Speed (tiles/s) | Cargo slots | Paint cannons | Turning | Unlocked by |
| --- | --- | --- | --- | --- | --- |
| Sloop | 3.5 | 3 | 1, 2 s reload | Quick | Start |
| Brigantine | 2.8 | 6 | 2 | Medium | Shipyard level 2 |
| Galleon | 2.2 | 10 | 3, broadside | Slow | Shipyard level 3 |

A sloop crosses the largest map in about 18 seconds, so every trip home to bank costs real time.

**Fleet** (owner, 2026-12-06)

- Each captain starts a voyage with one sloop and may buy more ships, up to 3, at a harbour island they have claimed, paying with gold carried on board. Banked gold is never spent. Ships cannot be bought at the home dock.
- The player taps a ship, or its icon in the ship strip, to select it, then taps the map to order it. A ship without orders waits where it is.
- Each ship carries its own cargo and purse; banking, salvage, claims and paint work per ship.
- A ship costs 10 gold from the buying ship's purse; only sloops can be bought (the shipyard may add bigger classes in M5). A Buy button shows when the selected ship is stopped at the dock of a harbour island its captain holds; the new ship waits beside that dock. (owner, 2026-12-06)

**Loot**

| Source | Yield | How |
| --- | --- | --- |
| Fish | 1 fish | A patch of 2 to 3 fish bobbing in the water; sail over it; respawns |
| Wood crate | 1 wood | On a beach; stop beside it while a boat fetches it; respawns |
| Wreck | 2 to 4 cargo, some gold | Beached; stop beside it for 3 s while a boat salvages it |
| Treasure spot | 5 gold | Revealed by map pieces and bottles; may lie inland: the crew rows ashore and walks to it, so inland spots take longer. A dug spot comes back after about 90 s, hidden until revealed again |
| Claimed island | 1 gold every 20 s while held | Dock for 3 s to raise your flag |

The sea is for sailing, fighting and fishing; loot on land is fetched by the ship's boat, and inland treasure on foot. Boats and crew are drawn only: the simulation rule is the ship's stop timer (owner, 2026-12-06).

**Merchant ships and safe harbours**

Neutral merchant ships give every captain a choice: run a safe harbour that merchants trade at for growing income, or raid them for a big haul and drive them away.

- A merchant enters from a random map edge about every 20 s (at most 6 at once), carrying 8 to 16 cargo. About 60% are traders; about 40% are passers that sail to the far edge of the map and leave without trading (their route is not shown: where a merchant heads stays a mystery).
- A trader picks a port among the home docks and claimed islands, scoring each by distance, the port's offer (dock level) and its safety. Its route shows as a dotted line.
- Trading at your port pays you 1 gold per cargo unit, banked at once. Claimed islands pay half.
- Each paint hit on a merchant drops 2 cargo; three hits drench it, it drops everything and flees off the map. The captain who lands the third hit also gets a bounty of 50% of the merchant's starting cargo in gold (rounded down), banked at once.

| Port safety (0 to 100, starts at 70) | Change |
| --- | --- |
| You raid a merchant anywhere (trader or passer; the bounty does not change this) | All your ports lose 25 |
| Anyone raids a merchant within 8 tiles of a port | That port loses 10 |
| Time passes without raids | Recovers 5 every 10 s |
| Safety below 30 | Merchants refuse to trade there |

Safety resets every voyage in version 1. A lasting renown that carries between voyages is a possible later addition.

**Paint shots (combat without sinking)**

Paint stays on a ship until it is cleaned, so the paint you see is the ship's condition: a heavily painted captain has a real reason to sail home.

| Rule | Value |
| --- | --- |
| Each hit | Adds 25% paint coverage (up to 100%) and drops 1 cargo as a crate anyone can grab |
| Speed | 10% slower for every 25% of coverage |
| Crew scrubbing at sea | The crew scrubs it off slowly: 25% coverage every 20 s |
| Cleaning at your home dock | Fully clean in 3 s |
| 100% coverage: **drenched** | Sails down, drifting for 3 s, half its cargo dropped; coverage then drops to 75% |

- Ships never sink or leave the voyage. Home waters are a no-shooting zone.
- Merchant ships follow their own simpler rule (see Merchant ships above) and are never cleaned.

**Paint look** (presentation only; the simulation tracks hits and coverage)

- Paint balls are the shooter's colour, with a short coloured trail.
- A hit throws a splash of droplets and a small puff of coloured mist.
- Paint sticks to the hull and sails as glossy, dripping slime where it hit. Coverage builds up visibly, and a ship hit by several captains shows several colours.
- Cleaning removes paint in patches, not as an even fade, so players see it being scrubbed off.
- Technique: each ship has a small paint mask; every hit stamps a splat into it at the hit position. A shader draws the mask as glossy slime over the ship sprite and uses a noise pattern to dissolve it in patches as coverage falls. Splash and mist are CPU particles, which also work in web builds. No extra art is needed.

**Events** (at most one per voyage): a fog bank, tailwind lanes, a sea serpent that swallows crates, a sudden treasure reveal.

**Catch-up:** the captain in last place finds message-in-a-bottle pickups (treasure reveals) more often, and the leader's ship glints gold so everyone can see it.

**Rewards:** all banked loot, plus a placement bonus of 50%, 25% or 10% for first, second and third.

## Harbour design

The harbour is the player's persistent island: it turns voyage loot into ships, perks and new kinds of voyage, and rewards coming back without punishing a missed day. Version 1 should take 5 to 8 hours of play to fully upgrade.

**Resources:** gold, wood and fish. Wood builds, fish feeds crew perks, gold buys everything.

**Buildings** (on 8 to 10 fixed plots, not free placement, which keeps touch input simple)

| Building | Effect | Levels |
| --- | --- | --- |
| Dock | Repairs and refits; higher trade fees from merchants | 1 to 3 |
| Shipyard | Unlocks Brigantine (level 2) and Galleon (level 3) | 1 to 3 |
| Lumber camp | Produces wood over time | 1 to 3 |
| Fishery | Produces fish over time | 1 to 3 |
| Lighthouse | Larger vision radius on voyages | 1 to 2 |
| Map maker | A third chart to choose from; starts voyages with a map piece | 1 to 2 |
| Tavern | Crew perks: faster reload, faster salvage, faster claiming | 1 to 3 |

**Timers:** production accrues in real time and stores up to 8 hours. Builds take 0 to 5 minutes. Nothing can be bought to speed them up.

**Long-term goals:** cosmetic flags, sail colours, statues and decorations bought with gold.

**Persistence:** a local, versioned save file, written after every change and every voyage.

## AI captains

Each voyage has 2 or 3 AI captains with a name, a flag colour and a personality. Personality changes what a captain wants, never how well it steers, and every captain is deterministic for a given seed.

| Captain (placeholder name) | Personality | Plays like |
| --- | --- | --- |
| Merchant Molly | Trader | Keeps her port safe, never raids merchants, claims islands as trading posts |
| Barnacle Bob | Bully | Raids merchants and whoever carries the most cargo, banks late |
| Captain Compass | Explorer | Clears fog first, goes for wrecks and treasure, raids only far from ports |
| Sly Sal | Opportunist | Raids merchants near rivals' ports to ruin their safety, grabs dropped cargo |
| Cautious Cora | Turtle | Guards her home waters, chases raiders away, banks often |

**Decision model:** a utility AI. Twice a second each captain scores its options (a crate, a wreck, a treasure spot, an island, a rival, a merchant to raid, guarding its port, sailing home) by value, distance, risk, cargo carried, time left and the effect on its port's safety. A personality is a set of weights on those scores.

**Movement:** grid pathfinding over the tile map inside the simulation, so voyages run identically without a screen.

**Difficulty (3 levels):** reaction delay, aim error, and how often a captain picks its second-best option. Higher difficulty never means faster ships.

**Rule:** AI captains use exactly the same commands as the player (sail to, target, claim). They have no extra information except what their own vision reveals.

## Art, audio and controls

Kenney's pirate pack (CC0, 64 px tiles, in `assets/kenney_pirate-pack/`) covers everything on a voyage; the harbour is missing a few buildings, and the game needs sound from elsewhere.

| Need | Pirate pack asset | Gap |
| --- | --- | --- |
| Ships, one colour per captain | 24 complete ships; hulls, sails and 6 flags in Ship parts | None |
| Sea, sand, grass, rocks | 96 tiles | None |
| Paint shots | cannonBall, tinted per captain | Paint splat drawn as particles |
| Crew and small boats | 6 crew sprites, dinghies | None |
| Hit effects | fire and explosion sprites | Not used: they read as violence |
| Harbour buildings | Stone towers and walls in the tiles | Shipyard, fishery, tavern, lighthouse |
| Sound and music | None | Needs another source |

The building gap has three options: render the pirate kit's 3D models to 2D sprites with a Godot script, assemble simple buildings from tiles, or use another Kenney 2D pack.

**Controls** (one model for touch and mouse, no virtual joystick)

- Tap or click the sea: sail there, with the route shown as a dotted line.
- Tap a rival: target it; your ship fires when in range.
- Tap a crate, wreck or island: sail to it and collect or claim.
- Long-press or right-click: cancel the order.
- Drag to pan, pinch or scroll to zoom; the camera follows your ship by default.

**Screen:** landscape, 1280 x 720 base resolution, touch targets at least 48 px. The voyage HUD shows cargo carried and banked, the timer and the live ranking.

## Technical design

The game logic is a pure simulation, separate from what draws it, so agents can run and test whole voyages headless. Godot 4 (latest stable at project start, version pinned in CLAUDE.md), GDScript only, 2D.

**Simulation and presentation**

- Everything under `src/` is plain GDScript with no nodes, no scene tree, no input and no clock. `presentation/` depends on `src/`, never the reverse, and `tools/check_layers.sh` enforces it.
- Inside `src/`, each area has its own folder (map, simulation, AI, harbour, persistence) with one-way dependencies.
- The simulation ticks at a fixed 20 Hz from a seeded random generator: the same seed and commands always give the same result.
- Presentation reads state and events, smooths movement between ticks, and never changes state directly. Another presentation (3D, a text view, a test harness) can replace it without touching `src/`.
- Player input, AI captains, test scripts and, later, network peers all send the same serialisable commands (sail to, target, claim), tagged with captain id and tick. A recorded command list replays a voyage exactly.
- Networking-ready: serialisable commands and state snapshots let a server run the simulation later. Version 1 builds no networking.
- Pathfinding uses Godot's node-free grid A* (AStarGrid2D) inside `src/map/`.

**Project layout:** see `CLAUDE.md`, which is the authority on structure.

**Scenes:** kept small, with most nodes and UI built in code. Hand-written scene files and their resource ids are a known source of agent errors; `.uid` files are committed.

**Save data:** JSON in the user data folder with a version number; migrations live in code and are tested.

**Exports:** presets for web (single-threaded, so no special server headers), iOS (via an Xcode project), Android, macOS, Windows and Linux, all built by one script.

## Verification

A milestone is done only when its checks pass headless from one command; human playtests are kept for feel and fun.

| Check | What it proves | Command |
| --- | --- | --- |
| Layer check | `src/` uses no nodes and never depends on `presentation/` | `tools/test.sh` |
| Unit tests (GUT or gdUnit4) | Rules, loot, banking, AI scoring work | `tools/test.sh` |
| Determinism | Same seed and commands, run twice, give an identical state hash | `tools/test.sh` |
| Map validity | 1,000 seeds: every island reachable, home docks fair within 15% | `tools/test.sh` |
| Scripted replays | Recorded command lists still reach the expected outcome | `tools/test.sh` |
| AI-vs-AI simulation | 200 all-AI voyages: win rate per personality and mode, trade versus raid income | `tools/simulate.sh` |
| Frame capture | Movie Maker frames of a scripted voyage, which an agent inspects | `tools/capture.sh` |
| Save round-trip | Save then load gives equal state; older saves migrate | `tools/test.sh` |
| Export builds | Every platform preset builds without errors | `tools/export_all.sh` |

**Balance targets** for the AI-vs-AI simulation:

- No personality wins more than 40% of 4-captain voyages at equal difficulty, in any mode.
- Raiding personalities win most 5-minute voyages and trading personalities most 15-minute voyages; at 10 minutes neither style wins more than 60%.
- Captains bank 3 to 8 times per 5 minutes of play, so the push-or-bank choice comes up often.
- On average, last place banks at least 40% of what first place banks, so it stays fun for everyone.

**Needs a human:** how sailing feels, whether it reads well on a phone screen, whether it is fun, and frame rate on a real mid-range phone.

## Milestones

The voyage is built and balanced first, then the harbour, then the platform exports, with three human playtests along the way.

```mermaid
flowchart LR
  M0[M0 Setup] --> M1[M1 Simulation core] --> M2[M2 Playable voyage<br/>Playtest 1] --> M2b[M2b Fleet] --> M2c[M2c Shore loot<br/>Playtest 1b] --> M3[M3 Rivals and trade]
  M3 --> M4[M4 Full voyage<br/>Playtest 2] --> M5[M5 Harbour] --> M6[M6 Platforms<br/>Playtest 3] -.-> M7[M7 Stretch]
```

| Milestone | Delivers | Done when (agent-checked) | Human gate |
| --- | --- | --- | --- |
| M0 Setup | Godot project, the tool scripts including the layer check, a sample test, pinned Godot version | `test.sh` passes; `capture.sh` writes frames of an empty scene | None |
| M1 Simulation core | Map generation at full size, sailing at set speeds, loot, banking, timer, all headless | Unit, determinism and map-validity tests pass | None |
| M2 Playable voyage | Map, ships and fog drawn; touch and mouse orders; minimap; HUD | A replayed voyage captures frames showing the ship sailing and collecting | Playtest 1: sailing feel, map size |
| M2b Fleet | Several ships per captain in the simulation, buying ships at claimed harbour islands, ship selection and the ship strip | Unit, determinism and replay tests pass; a replayed voyage captures frames of a player buying and ordering a second ship | None (Playtest 1b after M2c) |
| M2c Shore loot | Wood crates and wrecks on beaches, bobbing fish at sea, inland treasure reached on foot, boats and crew drawn for fetching, digging and claiming | Unit, map-validity, determinism and replay tests pass; a replayed voyage captures frames of a boat fetching beach loot and crew walking to treasure | Playtest 1b: fleet control and shore loot |
| M3 Rivals and trade | Paint shots, fouling, merchant ships, port safety, 5 AI personalities, 3 difficulty levels | 200-voyage simulation per mode meets the balance targets | None |
| M4 Full voyage | Events, catch-up, the three timed modes, end screen, sound | Replays cover every event; balance targets still met | Playtest 2: fun and readability |
| M5 Harbour | Buildings, production, upgrades, chart choice, save and load | Save round-trip passes; a 20-session economy simulation reaches full upgrade in 5 to 8 hours | None |
| M6 Platforms | Web, iOS, Android and desktop builds | `export_all.sh` builds every preset | Playtest 3: on a real phone |
| M7 Stretch | Lasting renown, crew morale, more events and captains | Decided after M6 | Decided after M6 |

## Agent workflow

The roles, review rule, model choice, autonomy rules and logs are defined in `CLAUDE.md`. Open questions for the owner are in `docs/questions.md`.
