# Questions for the owner

Open questions first. When answered, move the question to "Answered" with the answer, and record the outcome in `decisions.md`.

## Open
- Harbour economy is too fast with real voyage rewards (BAL-2, 2026-12-12). The model assumes Sprint/Standard/Long pay 14/29/44 gold and 5/10/15 each of wood and fish; AI captains now average 62/114/169 gold, 9/16/24 wood and 14/24/34 fish (20 voyages per mode). With those, full upgrade takes 3.65 h against the 5 to 8 h target. Options: A. raise building costs; B. credit only a share of the voyage result to the harbour; C. accept about 4 h. Recommendation: A, as a new task that sets the costs with the model and the measured rewards, so the end screen matches what is credited. The measurement is from AI captains; a person may earn more or less.
- Shore-loot rules, after Playtest 1b (owner 2026-12-06, scope answered, see decisions.md): big ships never closer than one water tile to land (check one-tile channels stay passable), the small boat does the shore trip, wood crates further inland with a walk time like the dig; longer fetch timings are fine. Needs a spec, Opus review and re-recorded replays.
- Fog ideas, to decide after Playtest 1 (owner wants to see the plain fog first, 2026-12-05):
  - A wider see-through fog edge (1 to 2 tiles of partly transparent fog beyond vision); presentation only.
  - A spyglass pickup that widens vision for a while or reveals one area (simulation rule, like bottles; M4?).
  - Parrot scouts: a command that sends a parrot ahead to reveal fog; rivals could scout too (new sim unit; M4 or M7; balance against the Explorer captain).
- Check at Playtest 3 (real phone): is tapping the home port (dock plus 1 tile of slop) easy enough with a finger, or should the slop widen, or should a tap anywhere on the home island go home? Owner tested on a laptop (2026-12-06).
- Harbour buildings art (needed by M5; HARB-P4 used drawn shapes plus one Kenney tower tile, owner may still want real sprites): render the pirate kit's 3D models to sprites, assemble from tiles, or use another Kenney 2D pack?
- Sound and music (needed by M4): which source? (AMB-2 built the cue layer with a silent player; the cues to source are cannon, hit, drench, bank, claim, merchant trade, ship select, ship order.) **Answered 2026-12-20: generated ambience and SFX plus Kenney Impact Sounds (AMB-4), owner listened and approved.**
  - Owner idea (2026-12-06): a voice "Ahoy!" when a ship is selected and "Aye aye!" when it is given a target (fits the M2b ship selection). Even without sound, a short caption by the ship could show the line; explore later.
- Shore loot landing (owner decision 2026-12-20, `decisions.md`): proposed in LOOT-1, to confirm: "close to the island" = ship within 8 tiles of the target island's coast; rowing at about 60% of the Sloop's sailing speed and walking at about 30% (as tiles per second); two ships may use the same beach. Open: should a far ship sail to the sea cell nearest the target, then switch to the close rule?
- Idea (owner 2026-12-20, after LOOT-3): terrain on islands (rock ridges, lagoons) that forces a longer walk, so the player decides between sailing round or walking. `LandPath` already treats rock as an obstacle; needs map generation work. Decide after trying the new landing rules.
- 3D view, organic islands and more travel (owner ideas 2026-12-20; nothing decided, the current game stays as it is; decide after Playtest 3):
  - 3D view: fixed camera, always north, slightly raised, orthographic (about 58 degrees); the point is depth and liveliness (shaped hulls, animated sails and flags, shadows), not a free camera. Owner liked a 8 degree lean toward the camera for ships. Kenney Pirate Kit models (CC0, `~/Downloads/kenney_pirate-kit`) cover ships, palms, rocks, patches, docks, towers, boats. Mock renders and project: `/Users/roger/develop/tt-view-mock` (outside the repo; sea and colours need work, grass patches too small).
  - Modify this project or start a new one? Recommendation: modify. `src/` and its tests carry over and only `presentation/voyage` (about 4,100 lines) is replaced; start anew only if the map moves off the tile grid.
  - Organic island shapes: keep the tile grid for rules and draw smooth coasts over it (cheap), or free-form islands (rewrites `src/map`, pathfinding, validator, loot rules)?
  - More time spent travelling between islands to reach loot: try bigger maps, slower ships or longer loot distances in the current game first (balance change, no rewrite). For scale: Warcraft II maps are 32x32 to 128x128 tiles and Age of Empires II 120x120 to about 240x240; ours are 48x30 to 64x40 (a sloop crosses 64 tiles in about 18 s). Larger maps would need a minimap and bigger fog handling.
- Landscape only, or portrait on phones as well?
- Final captain names and personalities.

## Answered
- Shore loot (owner ideas after replaying the Playtest 1 fixes)? **Yes, as a new milestone M2c before M3: wood crates and wrecks lie on beaches and are fetched by a small boat; treasure may lie inland and the crew walks to it; a boat rows ashore to raise a claim flag; fish stay as floating crates at sea; boats and crew are visual only, the ship's stop timer is the rule** (owner, 2026-12-06).
- Fleet details for M2b: price, class, buy flow? **10 gold flat from the buying ship's purse; sloops only (bigger classes may join with the shipyard in M5); a Buy button appears when the selected ship is stopped at the dock of a harbour island you hold, greyed out if the purse is short or the fleet is full; the new ship waits beside that dock and selection stays on the buyer** (owner, 2026-12-06).
- Fleet? **Yes, before M3: start with one ship, buy more during a voyage at a claimed harbour island with gold on board, up to 3 per captain; tap a ship (or its icon) to select it, then tap to order; idle ships wait** (owner, 2026-12-06).
- Vision shape, given the spikes at the circle's tips? **A straighter edge: octagon, radius 5.5** (owner, 2026-12-06, Playtest 1).
- Should a known treasure spot show and be tappable under fog? **Yes: the X shows through fog on map and minimap, and tapping it sails to the dig spot** (owner, 2026-12-05).
- What do rivals do in M2 (before AI)? **They sit at their home docks** (owner, 2026-12-05).
- What does the player see in explored areas out of sight? **Terrain, crates, wrecks and claims live on every explored tile; rival ships only within the 5-tile vision** (owner, 2026-12-05).
- How is a playtest voyage set up? **A plain debug start panel: 3 or 4 captains, 5/10/15 min, seed with a random button, restart** (owner, 2026-12-05).
- How does a voyage end in M2? **A minimal overlay with banked values and places; the real end screen is M4** (owner, 2026-12-05).
- When a ship could bank or claim and also salvage, which wins? **Dock work (banking, ordered claim) first** (owner, 2026-12-05).
- Keep wrecks and treasure away from docks? **Yes, at least 2 tiles from home and island docks** (owner, 2026-12-05).
- Widen the 15% fairness? **Only if needed: then ignore each dock's 1 to 2 worst nearby sites** (owner, 2026-12-05). Not needed: the generator averages 1.26 attempts per map.
- Can rivals take a claimed island? **Yes, by docking for 3 s** (owner, 2026-12-05).
- Is island income banked directly or carried? **Banked directly** (owner, 2026-12-05).
- How are ties placed? **Tied captains share the better place** (owner, 2026-12-05).
- Is unbanked cargo at the end lost? **Yes** (owner, 2026-12-05).
- Should banking take time? **Yes: one item every 0.5 s while stopped at the home dock; the purse counts as one item; leaving early keeps the rest** (owner, 2026-12-05).
- What does a cargo slot hold, and does gold use slots? **1 wood or fish per slot; gold in an unlimited purse** (owner, 2026-12-05).
- How much are wood and fish worth against gold for ranking? **All worth 1** (owner, 2026-12-05).
- How are treasure spots revealed in M1? **Some wrecks hold map pieces** (owner, 2026-12-05).
- How is home dock fairness measured? **Mean sea-path distance to the nearest 6 loot sites, within 15%** (owner, 2026-12-05).
- Layering: may `persistence` use `harbour`? **Yes, keep persistence → harbour allowed** (owner, 2026-12-05).
- Which Godot 4 version to pin? **Godot 4.7.2 stable**, installed in /Applications with a `godot` link in ~/.local/bin (owner, 2026-12-05).

## 2026-12-08 M3-T13 Balance: targets cannot be met with constants alone
Baseline: `docs/reviews/m3-balance-baseline.md`. Misses: explorer wins 42-48% (limit 40%); raid income about 1 gold vs 28-145 trade; banks per 5 min 16-20 vs 3-6; fleets stay at 1 ship. Question: may AI behaviour changes (minimum load before banking, raids that outscore loot, earlier ship buying) become new tasks, or should the targets or raid/bank rules in the design change?

## 2026-12-12 BAL-1 Balance re-run: remaining misses
Numbers: `docs/reviews/bal-1.md` (5 min 200 voyages; 10 and 15 min 100 voyages, because 200 takes over an hour per mode). Much better than the M3-T13 baseline (no personality above 40%, banks per 5 min down from 16-20 to about 3-9, raid income and fleets now non-zero). Still missing: (1) bully, turtle, opportunist bank 6.5-9.2 times per 5 min (target 3-6; explorer 2.9 at 15 min); (2) at 15 min trader wins 23.8% vs bully 26.2% and explorer 36.2%, so traders do not win most; (3) at 15 min last place banks 37.6% of first (target 40%). Question: should these become AI/catch-up tasks (higher minimum load before banking for bully/turtle, stronger trader scaling at long modes, stronger catch-up at 15 min), or should the targets be relaxed (e.g. banks 3 to 8 per 5 min)? Recommendation: relax the bank cadence target to 3-8 and add one task for trader strength and 15 min catch-up, since simulation runs are slow and tuning blind is expensive.

**Answer 2026-12-12 (owner, BAL-1):** relax bank cadence target to 3 to 8 per 5 min; add one task (BAL-3) for trader strength at 15 min and 15 min catch-up. See `decisions.md`.

## 2026-12-12 BAL-3 Traders do not win most 15 minute voyages
Numbers: `docs/reviews/bal-3.md` (100 voyages per mode). After two AI tuning rounds, at 15 min traders (Trader + Turtle) reach 41% summed win rate against raiders 50% and Explorer 34% (round 2; main today: 43%, 46%, 36%). Trader alone is 20% (main 24%). Explorer's edge is island income from taking islands back; merchant payouts are about equal for all. Catch-up (last place at least 40% of first) is reachable: 41.0% and 41.5% in the two rounds, main is 37.6%; it is not merged.
Options:
- A. Add a sim rule that rewards trading in long voyages, for example merchant payouts 50% higher for a captain who has not hit a merchant this voyage. This is a new gameplay rule, and its numbers would need tuning.
- B. Relax the 15 minute target to "no personality above 40% and neither raiders nor traders above 60%" (as at 10 min). Main already meets this; the remaining work is catch-up only, without worsening Turtle's bank cadence.
- C. Keep the target and allow a larger AI rework (how captains value claiming, holding and buying ships). Cost and result are uncertain; a check of all three modes takes about 20 min with runs in parallel, and well over an hour one at a time.
Recommendation: B, then judge the mode's feel in Playtest 2. AI weights moved results only a few points, and the AI-only numbers may not reflect how people play.
Also for information: treasure spots never respawn, so catch-up bottles can have nothing to reveal late in a long voyage.

**Answer 2026-12-12 (owner, BAL-3):** B (relax the 15 min target); treasure spots should respawn (BAL-4); catch-up gets one light tuning pass (BAL-5); balance need not be tight. See `decisions.md`.
