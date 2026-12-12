# Decisions

Newest first. One entry per decision: date, decision, reason, who decided.

Implementation choices of finished milestones (M0, M1 tasks) are in `decisions-archive.md`; search it when a detail is needed.

- 2026-12-12 (owner, BAL-3): option B. The 15 min target is relaxed to "no personality above 40% and neither raiders nor traders above 60%" (as at 10 min); traders need not win most 15 min voyages. Reason: AI weights moved results only a few points and AI-only numbers may not match human play; judge the feel in Playtest 2. Balance does not need to be tight. Remaining work: catch-up only (BAL-5), without worsening Turtle's bank cadence.
- 2026-12-12 (owner, BAL-3): treasure spots respawn, so late catch-up bottles still have something to reveal (BAL-4). Delay, place and cap are small technical choices for the implementer, logged here.
- 2026-12-12 (HARB-P2, Claude): voyages and the harbour. (1) Bug fix: `HarbourRules.PLAYER_CAPTAIN` was 0, but captain ids start at 1, so no real voyage could be credited; now 1 (replaces "no captain 0" in the M5-T3 entry below). (2) The voyage serial is the profile's `voyages_played`, raised and saved when the voyage is created; a voyage that cannot be created costs nothing, an abandoned one credits nothing and its fish stays spent. (3) With a tavern the crew is always fed when the fish allows; the spec's untoggle waits for a chart or voyage setup screen. (4) The HUD gets brigantine and galleon buy buttons, shown only when the shipyard unlocks them, so the shipyard changes the voyage. (5) Map maker level 1 (third chart) has no effect until there is a chart screen; level 2 gives the start map piece.
- 2026-12-12 (M4-T6, Claude): four new replays `m4_sprint_fog` (sim seed 5), `m4_standard_reveal` (59), `m4_long_tailwind` (1), `m4_standard_serpent` (4), all on map seed 85 with 4 captains: AI voyages recorded, then played back with commands only. `tools/scan_m4_seeds.gd` picks the first seed whose planned event has the wanted kind and whose run shows the wanted occurrence (bottle pickup, swallowed crate). Not scripted: a rival inside the fog bank and a ship in a lane (spec extras; the test asserts modes, event kinds, bottle pickup and swallowed crate). The four older replays were not stale, so none was re-recorded. End screen columns: place, captain, banked, gold/wood/fish, bonus with percent, total, "at sea" (muted); the title names the mode. Event drawing is one `EventLayer` above ships and below fog, with pure `EventLook` helpers.

- 2026-12-12 (M4-T5, Claude): replay `m1_basic_loop` re-recorded (reason "M4 four events in the planner"): hash changed, results identical per captain (60/1, 14/4, 29/3, 30/2); the other three replays are unchanged. Lane ends use roundi and clamp; the serpent re-picks its waypoint every tick while inside the waypoint cell (harmless).
- 2026-12-12 (M3-T18, Claude): the T7 Observation leaks are closed by the owner's 2026-12-05 rule (explored tiles show claims and known treasure live), so flags are public and a treasure dug out of sight leaves the list at once, as on the player's screen. Wreck contents are frozen at last seen. No behaviour change.
- 2026-12-12 (M3-T13a, Claude): merchant rework built as the owner decided. Choices: constants `MERCHANT_PASSER_PERCENT` 40 and `MERCHANT_BOUNTY_PERCENT` 50; role drawn from `state.rng` right after the cargo kinds (always drawn, so the draw order is fixed); a passer's route goes to the reachable edge cell farthest from its spawn (ties lower y, lower x) and it stays `SAILING` (raidable) with no port; bounty = floor(starting_cargo * 50 / 100), paid even though hits dropped cargo earlier; a merchant spawned when no port accepts merchants keeps its "leaves unpaid, cargo cleared" rule and has starting cargo 0 (no bounty). Replays m1_basic_loop, m1_generated_map, m2b_fleet, m3_ai_voyage re-recorded (reason "M3-T13a merchant roles, passers, bigger cargo, drench bounty"); results before to after, captains 1-4: m1_basic_loop 32/2, 20/4, 24/3, 33/1 to 60/1, 15, 29/3, 30/2; m1_generated_map 35, 34, 25, 15 to 22/4, 27/3, 33/1, 29/2; m2b_fleet 8, 12, 8, 8 to 4, 0/3, 15/1, 0/3 (the buy still happens); m3_ai_voyage 44, 59, 89, 152 to 23, 85, 54, 158.
- 2026-12-12 (owner, BAL-1): accepted BAL-1's recommendation. Bank cadence target relaxed from 3 to 6 to 3 to 8 per 5 minutes (bully and turtle bank often by design: 6.5 to 9.2). Remaining misses become BAL-3: traders must win most 15 min voyages and last place must bank at least 40% of first at 15 min. M3-T13 and BAL-1 closed as done.
- 2026-12-11 (owner, M3-T13): the balance baseline missed (explorer wins 42-48%, raid income about 1 gold, banks 16-20 per 5 min, fleets stay at 1 ship). Owner chose to change the rules and AI, not the targets: merchant cargo 8 to 16; merchants are traders (about 60%) or passers that cross the map without trading (about 40%), max alive 4 to 6; drench bounty of 50% of the merchant's starting cargo, banked at once; port safety penalty stays 25. Rows M3-T13a, M3-T13b, then M3-T13 re-run. Banking frequency and fleet size are not yet addressed; if they still miss, M3-T13 raises NEEDS_OWNER.
- 2026-12-11 (M2d-T2b, Claude): the four replays were re-recorded after the shore buffer merge (reason "M2d shore buffer: ships keep one water tile from land, new stop cells and maps"); fixtures needed no change, the fleet script still buys a ship and banks on its regenerated map. Before to after, value/place per captain 1..4:
  - `m1_basic_loop`: the old embedded map no longer parsed (new site fields); fixture map rebuilt, results 32/2, 20/4, 24/3, 33/1.
  - `m1_generated_map`: generated map changed; 26/4, 33/1, 28/3, 31/2 to 35/1, 34/2, 25/3, 15/4.
  - `m2b_fleet`: seed 85 map changed; 13/2, 12/3, 0/4, 14/1 to 8/2, 12/1, 8/2, 8/2 (buy at tick 793 still happens).
  - `m3_ai_voyage`: generated map and AI stop cells; 44/4, 69/3, 119/2, 138/1 to 44/4, 59/3, 89/2, 152/1.
  - Also `test_start_map_piece_reveals_the_spot_nearest_the_players_home` fixture: access cells sat next to rocks (inside the buffer, so closed); map made taller so they are open.
- 2026-12-11 (M5-T6, Claude): economy simulation is `tools/simulate.sh --economy` (code in `tools/economy_simulation.gd`; the spec's `simulate_economy.sh` name was dropped, spec updated). Spec model run unchanged; **no costs or rates were tuned**, the M5 starting numbers pass: base case full upgrade at 5.20 h after 17 sessions (window 5 to 8 h); rewards x1.2 4.78 h; rewards x0.8 6.75 h in 21 sessions; gaps x0.8 4.17 h; gaps x1.25 6.48 h; no visit found a producer at its 8 h cap. The base case sits near the 5 h floor, so faster rewards from the M3/M4 balance pass could undershoot: re-run after that pass. Tavern feeding is modelled as always feeding when fish allow. Why: the task asks for a check, and the numbers are inside the windows.

## 2026-12-11 M5-T4 harbour effects in the voyage (small choices)
- Bonus shape lives in `src/sim/voyage_bonuses.gd` (`VoyageBonuses`: keys, defaults, validation, `normalised`, `scale`, per-captain lookups); `src/harbour` builds it (`HarbourEffects.bonuses`), so `src/sim` never reads `src/harbour`. Bonuses apply to the captain in slot 0 only; every other captain reads the defaults.
- Recorded in `VoyageState.bonuses` and in replays (`Replay.bonuses`), each written to the dictionary only when not default, so states and replays without bonuses hash and serialise exactly as before (no replay re-recorded). `from_dict` accepts a missing key; a present key must be a full valid set (an empty dictionary is rejected). Replay `format_version` stays 2.
- Validation is strict: exactly the 8 keys; vision 0..2, trade fee 100/125/150, clean ticks 20/40/60, start map pieces 0..1, tavern percents 1..100; buyable classes unique known names including "sloop".
- Scaling: `ticks * percent / 100` rounded down, minimum 1 tick (a 0-tick action or reload would act every tick). Reload scales the class reload; salvage scales wreck salvage `WORK_TICKS` only (not beach-crate fetch or digging, as the spec names `WORK_TICKS`); claim scales `CLAIM_TICKS`. Clean step = `clean_ticks * CLEAN_POINTS / 100` ticks (60/40/20 give 3/2/1).
- Trade fee: `payout * percent / 100` for the owner's payout at its home and claimed islands. M3 already had the dock-level hook in merchant port choice (`Ports.dock_level`, offer `1 + 0.25 * (level - 1)`), so the player's level is now `1 + (fee - 100) / 25`, as the spec allows when the hook exists.
- Vision: the radius is `VISION_RADIUS + vision_bonus` for the player's fog, start fog and `Visibility` (one shared shape). Inside an active fog bank the bank's vision applies to everybody, bonus or not.
- Buying: `BuyShipCommand.ship_class` (class name, default "sloop"; the key is written only for other classes, so old commands and replays are unchanged). New rejection `class_locked` (also for unknown names), checked after `not_at_own_harbour` and before `not_enough_gold`. Prices `FleetRules.PRICES` sloop 10, brigantine 25, galleon 45. The HUD buy button still offers sloops only (presentation is a later task).
- Start map piece: at voyage creation each piece reveals the undug spot nearest the player's home dock (`TreasureReveal.reveal_nearest`, no random draws); its `treasure_revealed` event (tick 0) is the voyage's first drained event.
- Feeding: `HarbourEffects.feed_cost(mode)` 2/4/6 (0 for an unknown mode); helpers `crew_cost` (0 without a tavern) and `can_feed` for the chart-picking glue. A building being upgraded counts at its completed level (not the target); a missing dock counts as level 1.
- `ChartOffer.offers`: per chart, in order, map seed and sim seed (each 0..2^31-1), mode (drawn from the modes not offered yet), captains (3 or 4); the Map maker's third chart extends the same first two.
Decided by: implementer (M5-T4), review pending.

## 2026-12-11 M5-T3 production, collect, credit, cosmetics (small choices)
- Production data in `BuildingData`: `SECONDS_PER_UNIT` (lumber 150/100/70, fishery 180/120/85), `PRODUCES` (lumber -> wood, fishery -> fish), `PRODUCTION_CAP_SECONDS` = 8 h. `HarbourBuilding.settle` uses `stored = max(stored, min(stored + u, cap))`, so stored above the current cap is never reduced. `advance` settles only at `ready_at` (before a level change); time after that is settled by collect.
- New error codes: collect `not_producer` (building exists but does not produce), `not_built` (producer absent or still level 0); an upgrading producer (level >= 1) can be collected. `credit_voyage` returns `no_player_row` (nothing changed) when the result has no captain 0. Stock additions (collect, credit) clamp each resource to `RESOURCE_MAX`; the excess is lost.
- Cosmetic catalog `CosmeticData` (ids, gold price): flags `default_flag` 0, `red_flag` 10, `blue_flag` 15, `green_flag` 20, `black_flag` 30, `gold_flag` 40; sails `default_sail` 0, `red_sail` 10, `blue_sail` 15, `green_sail` 20, `black_sail` 30, `gold_sail` 40; statues `anchor_statue` 60, `mermaid_statue` 80, `kraken_statue` 100, `captain_statue` 120.
- Cosmetic rules live in `CosmeticRules` (keeps `HarbourRules` small). Error orders: buy `unknown_item`, `already_owned`, `not_enough_resources` (gold); set flag/sail `unknown_item`, `wrong_kind` (new code: item of another kind), `not_owned`; place statue `unknown_item`, `wrong_kind`, `not_owned`, `plot_not_decor` (any plot other than 7 and 8), `plot_occupied` (another statue there). Buying does not select.
- Statues: `HarbourState.statues` maps plot (7, 8) -> statue id, saved as `"statues": {"7": id}` (string keys, as JSON keeps them; required key). A statue stands on at most one plot: placing a standing statue on the other plot moves it; on its own plot it is a no-op. No removal command (not in spec). `from_dict` rejects other plot keys, unowned or non-statue items and one statue on two plots; owned items must be catalog ids and the selected flag/sail of the right kind.
- Command types: `collect` {building}, `buy_cosmetic`, `set_flag`, `set_sail` {item}, `place_statue` {item, plot}.
Decided by: implementer (M5-T3), review pending.

## 2026-12-11 M4-T7 AI uses bottles and events (start values)
AI behaviour only; no sim rule changed.
- `Observation` gains `bottles` ({id, tile, expires_tick}, only bottles in sight now through `Visibility.can_see`, so a bottle inside an active fog bank shows only within 2.5 tiles), `trailing` (this captain is in `state.trailing`; public) and `fog_bank` ({cell, radius} of the active bank; event params are public).
- New option `BOTTLE` (after BUY_SHIP, before the combat kinds), offered only while the captain trails. Value `OptionScorer.BOTTLE_VALUE` = 3.0 gold-equivalents (a treasure chest is 5, but after the bottle a sail and a dig are still ahead), discounted by distance like every option. Skipped when the ship would arrive on or after `expires_tick`, when there would be no time left to bank, and when an own ship sits or once sat on the bottle while it stayed (the sim left it: nothing left to reveal; the AI remembers such "dead" bottles, checked every tick, until they expire, so the ship does not flip between the bottle and its next target). Target key `bottle:id`, so two ships of a captain never chase one bottle. Not trailing: bottles are ignored (a ship may still take one by sailing over it).
- Fog bank keep course: crates, wrecks, treasure and docks already stay in `Observation` out of sight, so orders to them are kept (tested). A bottle chosen by a ship that is hidden by an active bank is remembered (`AICaptain.kept_bottle`) until it expires, the bank ends, or an own ship is within 2.5 tiles of it (where it would be seen). Chase targets are unchanged.
- Treasure reveal: spots revealed by the event or a bottle are in `Observation.treasure` (known spots) and scored by the existing TREASURE option on the next decision (tested; no code change).
- `tests/replays/m3_ai_voyage.json` re-verified, unchanged (only `recorded_because` updated, to "M4-T7 AI chases bottles and uses events"): values 44/69/119/138 before and after (same commands and hash: in that voyage the new options never changed an AI decision; the behaviour is covered by `tests/unit/ai/test_ai_bottles.gd` and `test_ai_events.gd`).
Decided by: implementer (M4-T7), review pending.

## 2026-12-11 M3-T19 AI banking, buying and raiding (start values)
AI behaviour only; no sim rule or SimConstants value changed. Found: purses never reached the 10-gold ship price (wreck gold 1 to 3, treasure 5, and every bank empties the purse), so no AI ever bought; ships banked any load; merchants with cargo were rarely seen outside home zones, and balls aim at a merchant's position at fire time, so a moving merchant (2.5 tiles/s) is missed beyond about 3 tiles.
- Banking: a non-forced BANK needs the personality rule "bank_min_load" (default `OptionScorer.BANK_MIN_LOAD` = 3.0 gold-equivalents, a full sloop; turtle 2.0, Cautious Cora banks often) or time left below `BANK_TIME_SHORT_FACTOR` = 3 trips home; it is still offered on the home dock (finish unloading) and when the ship has no other option. Forced bank unchanged.
- Buying: while `FleetPlanner.wants_ship` (fleet below the limit, buy urge above the threshold, a held harbour other than home) the ship with the largest purse (`FleetPlanner.saver`, lowest id on ties) does not bank its purse; it sails off after its cargo is unloaded. This relies on `AICaptain.DECISION_TICKS` <= `BankingSystem.ITEM_TICKS` and AI commands running before banking in a tick (tested). Other ships bank their purses. A ship carrying the price gets a `BUY_SHIP` option to the nearest such dock, value `FleetPlanner.SHIP_VALUE` = 20 times the expansion weight; target key "buy" sends one ship per captain.
- Raids: a raid that pays after the port-safety cost is worth `CombatOptions.RAID_NEAR_FACTOR` = 2 times as much within `RAID_NEAR_TILES` = 10 tiles (never makes a non-paying raid worth doing, so trader and turtle choices stay); a full ship does not raid unless "raid_rival_port_bonus" is above 1 (opportunist: raids to ruin rival port safety). The AI aims ahead of moving merchants and rival ships (velocity from sightings normally DECISION_TICKS apart, at most `AICaptain.VELOCITY_MAX_GAP_TICKS` = 20, times ball flight time) and re-aims when the lead moves more than `LEAD_RESEND_TILES` = 0.25.
- `tests/replays/m3_ai_voyage.json` re-recorded for this AI change (values were 44/113/150/149, now 44/69/119/138).
- Known gap, for owner review: a saver on the home dock with a full hold and the ship price leaves with its cargo unbanked (BUY outscores BANK), so the cargo is at risk on the trip to the harbour.
- Simulation, for owner review (`tools/simulate.sh --voyages 200 --modes N`, normal, 4 captains, default seed; "before" = main's AI on today's sim, run in this round). Per mode, before -> after:
  - Avg fleet (bully/explorer/opportunist/trader/turtle): 5 min 1.01/1.00/1.01/1.00/1.01 -> 1.13/1.30/1.13/1.16/1.12; 10 min 1.00/1.01/1.00/1.00/1.01 -> 1.12/1.29/1.12/1.15/1.12; 15 min 1.01/1.02/1.00/1.00/1.01 -> 1.14/1.32/1.11/1.14/1.14. Max fleet now 2 to 3 (was 1 to 2).
  - Win %: 5 min 18.8/45.3/15.0/17.8/28.1 -> 28.4/30.3/21.9/19.1/25.3; 10 min 22.2/37.5/17.5/19.1/28.7 -> 27.8/29.4/20.9/20.3/26.6; 15 min 25.6/33.4/20.3/20.9/24.7 -> 26.9/29.4/20.0/21.9/26.9. Explorer no longer dominates.
  - Banks per 5 min (fewer, larger banks, as intended): 5 min 19.1/6.4/17.4/17.1/18.5 -> 8.7/4.1/7.1/6.0/8.7; 10 min 16.7/4.4/14.3/16.4/17.4 -> 6.9/2.6/5.5/4.9/7.6; 15 min 16.0/3.6/12.9/15.3/16.1 -> 6.0/2.3/4.7/4.4/6.9.
  - Raid income roughly doubles to triples (15 min 1.3/0.3/1.9/1.0/1.4 -> 4.2/1.6/5.2/3.1/3.2) but stays small next to trade (about 86 to 131).
  - Last place as a share of first: 49.9 % -> 44.1 % (5 min), 47.6 % -> 40.7 % (10 min), 45.3 % -> 37.4 % (15 min). The gap widens: a captain that buys early snowballs. Targets were not changed (owner question open); flagged for the owner with the M3-T13 balance pass.
- Review fixes: a sighting is kept for one decision the target is out of sight (one missed decision still gives a velocity); a loaded ship left without a target after the fleet assignment gets its held-back BANK instead of idling.
Decided by: implementer (M3-T19), reviewed (full-opus), review fixes applied.

## 2026-12-10 M5-T2b harbour state choices (orchestrator)
- Plots are derived from building records (each building holds its plot) and are not saved as a separate array; one source of truth, so they can never disagree.
- `max_level` compares `level + 1` with the max: a building upgrading to its max level returns `under_construction`, not `max_level` (error order in the spec puts `max_level` first, and the target is not yet reached).
- `from_dict` rejects a save with no Dock and requires the default flag and sail to be owned; it accepts only whole-number floats (JSON), stricter than `SimDict`. Catalog checks for owned cosmetics wait for M5-T3.
- `BuildCommand` uses its own `HarbourCommand` base (`type`, `now`), not the voyage `Command` (captain id, tick).
Decided by: orchestrator.

## 2026-12-08 M5 starting numbers (orchestrator choices, for owner review)
Spec: `docs/specs/m5.md`. All are start values; T6 (economy simulation) checks and may tune them. The costs were scaled by hand to the 5 to 8 h target and NOT run through a model in the spec round (the script tool was unavailable); T6 must prove them.
- Harbour: 9 plots (7 building, 2 decoration), one of each building, Dock level 1 pre-built. 19 levels, 510 gold, 327 wood, 48 fish in total; builds 0 to 300 s, several at once. Start stock 20 gold, 10 wood, 0 fish.
- Production in seconds per unit: Lumber 150/100/70, Fishery 180/120/85; 8 h storage cap, overflow lost.
- Effects: Dock trade fee 100/125/150 %, home clean 60/40/20 ticks; Shipyard unlocks Brigantine (25 gold purse) and Galleon (45) as in-voyage buys; Lighthouse +1/+2 vision for the player only; Map maker third chart, level 2 also 1 start map piece; Tavern reload 90/80/70 %, salvage and claim time 85/70/55 %, only if the crew is fed (2/4/6 fish for Sprint/Standard/Long haul).
- The voyage placement bonus is paid entirely as gold. Cosmetics are a gold sink outside "full upgrade".
- Player model for the economy sim: 20 sessions, about 20 min gaps; rewards 14/5/5, 29/10/10, 44/15/15 (gold/wood/fish) for Sprint/Standard/Long. Guesses until the M3 balance pass.
Decided by: orchestrator, owner review pending.

## 2026-12-08 M4 starting numbers (orchestrator choices, for owner review)
Spec: `docs/specs/m4.md`. All are start values; tune after Playtest 2 and the M3-T13 balance pass.
- Modes: Sprint 300 s, Standard 600 s, Long haul 900 s (the duration is the mode). Placement bonus 50/25/10 % of banked value, ranked on banked value; ties share the better place and rate (unchanged from M1).
- Result rows gain `bonus_percent` and `unbanked` (items left on board, lost) for the end screen.
- Bottles (message in a bottle): public floating pickups, no cargo slot, reveal the taker's nearest unknown treasure spot. First spawn not before 30 s; every about 25 s (about 15 s while someone trails); at most 3 alive; 60 s life; own RNG (`bottle_rng`) so merchant streams are not shifted.
- Catch-up: leader(s) flagged only if banked value > 0 and above someone else; trailing captains only when the gap to the leader is at least 5. A trailing captain's bottle is placed 3 to 8 tiles from their nearest ship, on fog they have seen, outside every rival's vision.
- Events: at most one, plan drawn at voyage creation from a salted seed: none 1, fog bank 2, treasure reveal 2, tailwind 2, serpent 2 (1/9 no event with all four), start at 25 to 60 % of the voyage.
- Fog bank 30 s, radius 5, vision apothem 2.5 inside (normal 5.5), hides ships and loot inside from outsiders. Treasure reveal: one spot to every captain at once. Tailwind: 2 lanes of 12 x 3 tiles for 40 s, x1.3 speed when heading within 60 degrees of the lane. Serpent: 40 s, 2 tiles/s, swallows one floating fish crate or dropped crate per 2 s within 1 tile (crates respawn as usual; beach crates, cargo and ships are never touched).
- Left out of M4 (see spec): AI use of bottles and events, balance re-run, sound.

## 2026-12-08 M2d shore rules (orchestrator choices, for owner review)
Spec: `docs/specs/m2d.md`. All numbers are start values; tune after Playtest.
- Shore buffer: a ship cell is open when it and its 8 neighbours are sea (map edge counts as sea); dock cells are always open. So channels need 3 water tiles across; one rule for every ship class and merchants (`Passability.is_open`).
- Dock approach: every dock needs an open orthogonal neighbour; the generator moves a dock up to 3 tiles outward (pier lengthened, stored as pier cells) or drops the harbour status.
- Boat distance: BFS steps over sea from the stop cell to the shore cell beside the beach tile; the stop cell is the open cell with the fewest steps (ties lowest y, then x). `MAX_BOAT_TILES = 4`; sites needing more are illegal (validator rejects, generator never makes them).
- Rowing `ROW_TICKS_PER_TILE = 8` (0.4 s), charged both ways. Wreck 60 + rowing (76 to 124 ticks); wood fetch 40 + 20 per walk tile + rowing (longest 164, 8.2 s); dig 60 + 20 per walk tile + rowing (longest 284, 14.2 s).
- Wood crates may lie up to `CRATE_MAX_WALK = 3` land steps inland; fish unchanged (sail over).
- Treasure beach choice: lowest total dig ticks, ties lowest y then x.
- Replays to re-record: T2 (generated maps, stop cells) and T3 (timings), with logged reasons; list in the spec.

## 2026-12-07 Treasure digs use the small-boat trip
- A dig follows the same rule as wood and wrecks: the big ship stops in deep water (the buffer rules of M2d), the small boat rows to the beach, then the pirate continues on foot to the X and back. Dig timing is rowing plus walking. Today the dig has no boat; M2d-T1 (spec, timings) and M2d-T4 (presentation) carry it. Owner, 2026-12-07, after a playtest.

## 2026-12-07 M3-T8 combat AI start values (for owner review)
- RAID_MERCHANT value = merchant cargo count * `raid_merchant` - `port_safety_care * 0.25 * 4.0 * own ports` (25 own penalty / 100; 4.0 gold-equivalents of trade per port), minus `port_safety_care * 0.10 * 4.0` for each own port within 8 tiles of the merchant (near-raid penalty 10). Options with value or score <= 0 are not offered, so a weight of 0 never raids.
- CHASE_RIVAL value = rival cargo count * `chase_rival`; risk = rivals near the rival's standoff cell minus the rival itself minus own non-drenched ships within 8 tiles of it (>= 0). Drenched rivals, empty rivals and anything inside any home zone are skipped.
- GUARD_PORT: offered for an own port with a raid in the last 30 s (600 ticks) or a rival carrying cargo within 10 tiles, and only when a shootable rival is within 10 tiles of the port. Value = `guard_port * max((100 - safety)/10, 1.0)`. Guard cell is 3 tiles from the port towards the rival; **for a home port it is 7 tiles (HOME_ZONE_TILES + 1)**, because a ship inside any home zone cannot fire.
- GRAB_DROPPED: value 1 * `grab_dropped`; skipped without a free slot, or if path length / speed would arrive at or after `expires_tick`.
- Close-in: the ship sails to the first route cell within 4.5 tiles of the target and stops there; a TargetCommand (zero aim offset) goes out within CANNON_RANGE + 1 = 7.0 tiles (inclusive), when the target is outside every home zone and the ship does not already aim at it. A moved target changes the goal cell, so the ship sails again on the next decision.
- `recent_raid` is true after any port safety penalty, including the captain's own raid. Grab value is flat (no lifetime discount yet) as a start value.
- Raid/chase stop cell: first route cell within 4.5 tiles of the target whose centre is outside every home zone; no such cell, no option. Chase risk counts rivals and friends around the rival's position.
- Observation additions: rival `cargo_count`, `drenched`; merchant `untouchable`, `cargo_count`; port `recent_raid`; own ship `target_kind`, `target_id`; `home_docks`. Code in `src/ai/combat_options.gd`. Replays unchanged.

## 2026-12-07 M3-T7b fleet management start values (for owner review)
- Buying: a ship with purse >= 10 (FleetRules.SHIP_PRICE), stopped on the dock of a held harbour island (never the home dock), fleet under 3, buys when `buy_urge = expansion * (1 - fleet/3) * time_left_fraction` is above 0.25. With expansion 1.0 and one ship the AI stops buying when under 37.5% of the voyage is left. At most one buy per decision; the buyer spends that decision on the purchase.
- Claim bonus: `expansion * 6` gold-equivalents on a CLAIM_ISLAND option, only while the fleet is under 3 ships and no harbour island is held (before: always).
- Placeholder `expansion` weights until T9: Trader 1.5, Turtle 1.3, Explorer 1.0, Opportunist 0.8, Bully 0.5 (`Personality.EXPANSION_DEFAULTS`). Trader and Turtle expand early, Bully late.
- Targets are assigned across ships greedily by descending score (`FleetPlanner`); BANK is per ship. Observation claims now carry `harbour`. Decided by: orchestrator spec, implemented by T7b.

## 2026-12-07 M3-T7 utility scoring numbers (orchestrator choice, for owner review)
- Values in gold: wood 1, fish 1, treasure 5, map piece 3, wreck = gold + items that fit + map piece; claim = floor(held seconds / 20) * 1 (after travel and the 3 s claim work) times `claim` weight + expansion bonus 6 times `expansion` weight.
- Distance: divisor `1 + tiles * 0.1 * distance_k` (10 tiles halve a value). Risk: visible rivals within 8 tiles of the target, 3 or more = 1.0; cost = risk * carried value * `risk` weight.
- Bank urgency: `2.0 * bank_urgency * (cargo fill + share of voyage used) / 2`. Forced bank (score 1000): path / speed + 10 s > time left; pickups that would not leave that time to bank are not offered.
- Ties: lower kind, then target id, then ship id; scoring draws no rng. `treasure` uses only the value weight (`explore` is unused until T8/T9).
- Claim value is weighted by both `claim` and `value`, and travel time counts in the held time and again in the distance divisor (intentional for now). The `port_safety_effect` input arrives in T8.
- Speed in scoring is the effective one (paint slows it); pickups must leave time for their work (fetch 2 s, salvage 3 s, dig, claim 3 s) plus the trip home; rivals inside the own home zone are no risk.
- Kinds COLLECT and HOME are replaced by CRATE, WRECK, TREASURE, CLAIM_ISLAND, BANK. Observation claims now carry `dock`.

## 2026-12-07 M3-T6 AI foundation
- Class is `AICaptain` (file `ai_captain.gd`); helper records `AiOption` (kind, target, cell) and `AiPath` (cached routes over `NavGrid`). Replays unchanged.
- A revealed crate not in sight now counts as present; only a crate whose cell is in sight and respawning is absent (no hidden info leaks).
- Ties for the nearest target are broken with the AI's own `SeededRandom`, never `state.rng`.
- An empty ship with nothing to collect idles (no command); it sails home only when carrying cargo or gold.
- "Time nearly up" = ticks left <= path to home / ship speed + 60 ticks (3 s).
- Revealed wrecks show their live contents even out of sight; T7 may freeze them to what was last seen.
- When a collect option becomes idle (target gone, nothing to carry) the ship gets a `CancelCommand`, once.
- A drenched ship keeps its target reserved (`taken`) so a sibling does not take it.
- No command for a ship already stopped on its option's cell, or while drenched (retried next decision).

## 2026-12-07 M3-T5 merchant hits and port safety
- Recovery follows the review-fix rule: +5 per 200 ticks, skipped for a port penalised in the last 200 ticks (`port_last_raid_tick`, hashed). This changes merchant port choice, so all three replays were re-recorded ("M3 port safety recovery"): m1_basic_loop and m2b_fleet results unchanged; m1_generated_map captain 3 value 25->28, place 4->3, captain 1 place 3->4. Flagged for the owner.
- Merchants inside a home zone cannot be shot (same zone rule as ships). A third hit drops all remaining cargo.

## 2026-12-07 M3-T4 merchant ships
- Replays re-recorded with reason "M3 merchants trade" (merchants spawn and pay the owner of the nearest port even when nobody shoots). Per-captain value (place) before -> after, captains 1-4: `m1_basic_loop` 25(1)->32(2), 14(3)->19(4), 14(3)->24(3), 18(2)->34(1); `m1_generated_map` 10->26, 18->33, 6->25, 17->31 (places unchanged); `m2b_fleet` 5->13, 0->12, 0->0, 0->14 (places 1,2,2,2 -> 2,3,4,1).
- Choices: extra merchant mode `LEAVING` (after trading or no port) so `FLEEING` stays for T5; event `merchant_spawned`; waypoint step kept inside `MerchantSystem` (no turn rate, so no shared `PathStep`); spawn draws from `state.rng` in the order edge, cell, cargo count, kinds, next-spawn jitter; `Passability` also used by `dropped_crate_system.gd`.

## 2026-12-07 M3-T3 target command and paint shots
- Replays `m1_basic_loop`, `m1_generated_map`, `m2b_fleet` re-recorded with reason "M3 paint state in hash" (new Ship target fields and the state lists `balls`/`dropped` plus `next_ball_id`/`next_drop_id` enter the hash): hash only, per-captain results unchanged.
- Choices: ranges and the home zone are inclusive (`<=`); dropped crates land on a ring of 8 fixed offsets (about 1 tile, chosen by drop id mod 8, no trig) so the ship that lost the item does not re-take it at once, falling back to the drop position when the offset spot is off the map or not sailable; a crate is grabbable while `tick < expires_tick`, then expires; a ball's flight uses its own distance (galleon/brigantine side balls); `VoyageState.from_dict` requires `balls`, `dropped` and both counters, and rejects crates off the map; the drench countdown (`PaintSystem.countdown`) runs before the cannons and scrub/clean (`PaintSystem.upkeep`) after, so a ball-set drench stands still exactly 60 ticks; `TargetCommand.from_dict` and `Ship.from_dict` reject aim offsets longer than 2 tiles; merchant targets are rejected `no_target` until T4/T5. Note for T13: range 6.0 exceeds vision 5.5, so a lone ship cannot target at the edge of its range (a second ship or a closer target is needed). Decided by: implementer, within spec.

## 2026-12-07 M3-T2 paint coverage
- Replays `m1_basic_loop`, `m1_generated_map`, `m2b_fleet` re-recorded with reason "M3 paint fields in hash, results unchanged": Ship state gained paint fields, so hashes changed; per-captain values and places are identical (25/14/14/18, 10/18/6/17, 5/0/0/0).
- Choices: `PaintRules` is its own file; scrub timer freezes (not resets) at the home dock; a hit above 100 is capped before drench; drenched ships reject all commands but cancel with "drenched" (CommandSystem). Decided by: implementer, within spec.

## 2026-12-06 M3 starting numbers (orchestrator choices in `docs/specs/m3.md`, flagged for owner review; tune in T13)
- Cannons: range 6 tiles, ball speed 12 tiles/s, hit radius 0.6, aimed at the target's position at fire time (no leading, so moving dodges). Reload sloop 2 s (design), brigantine 2.5 s, galleon 3 s; a volley fires one ball per cannon (galleon's three balls are a plain volley, no broadside geometry yet). Reason: design gives only the sloop's reload; simple rules first.
- `TargetCommand` only sets a target; it does not steer. The ship fires while the target is visible and in range; the target is dropped after 5 s out of sight. Player taps (T15) and the AI send a sail order too. Reason: keeps commands single-purpose.
- No-shooting home zone: 6 tiles around each home dock, for shooter and target alike.
- Hit drops the ship's last cargo item as a dropped crate that lives 30 s; grabbed by any ship with a free slot within 0.7 tiles. Drench drops floor(half) of cargo; purse gold is never dropped; a drenched ship ignores hits for its 3 s.
- Coverage is in steps of 5 points (scrub 5 per 4 s, dock clean 5 per 3 ticks), speed factor steps with whole 25% blocks.
- Merchants: speed 2.5 (flee 3.0), at most 4 alive, spawn every 20 s +/- 5 s, trade takes 2 s, claimed island pays floor(cargo/2). Port score = offer * safety/100 / (1 + distance/20).
- Port safety: -25 on the shooter's ports once per captain per merchant (the first hit), -10 on ports within 8 tiles of a merchant for every hit, +5 every 10 s regardless of raids (the design says "without raids"; the simple rhythm is flagged).
- AI: decides every 10 ticks, difficulty table (Easy 1 s delay, 1.2 tiles aim error, 25% second-best; Normal 0.5 s, 0.6, 10%; Hard 0.2 s, 0.2, 3%), personality weights in the spec T9 table, expansion appetite Trader 1.5, Turtle 1.3, Explorer 1.0, Opportunist 0.8, Bully 0.5; buy threshold 0.25.

## 2026-12-06 Shore loot: look now, rules after Playtest 1b
- Owner wants: small boat stops at the water's edge (half up on the sand) with one or two pirates walking the rest for wood and treasure; logs or planks instead of crates (stretch); later, big ships keep one water tile from land and wood crates move further inland with a walk time. Longer fetch timings are fine. Decided: presentation items now (M2c-T11, T12); rules changes (buffer, inland crates, walk times) wait until after Playtest 1b as a spec'd task. Reason: rules changes touch the sim, map validation and replays, and the buffer could block one-tile channels. Owner decided.

## 2026-12-06 Loop orchestrator on Sonnet, Opus on retry
- `tools/run_milestone.sh` runs each round on `${LOOP_MODEL:-sonnet}`; a `retry` (or leftover `doing`) row runs on Opus. Reason: M2c rounds showed the orchestrator's own Opus cost is small next to the Opus reviews and long Sonnet implementer sessions, and its work is mostly checklist-following; a failed task gets the stronger model. Rows keep their own implementer model and review depth; plan `full-opus` only for core invariants and `haiku` for mechanical rows. Decided by: owner.

## 2026-12-06 M2c-T5 replay results, before and after M2c (checked; T5 re-recorded nothing, the re-records were in T2 and T3)
Per-captain value (place) for captains 1 to 4 at 2bff77b (pre-M2c), 5236eab (after T2 maps) and now (after T3 rules). Every file carries a `recorded_because`; `test_replays.gd` still asserts the fleet purchase and that the bought ship banks.
- `m1_basic_loop`: 25 (1), 15 (3), 15 (3), 18 (2) then 24, 14, 14, 17 then 25 (1), 14 (3), 14 (3), 18 (2). T2: all four lose 1: the crate at each captain's mirrored (16,2) stop was a floating wood crate taken by sailing over; it became a beach crate, which sailing over no longer takes (T2 still had no fetch rule). T3: captains 1 and 4 (sloops) wait on the landing and fetch wood (`crate_collected` with `fetched`, tick 632), +1 each. Captains 2 and 3 (brigantine, galleon) fetch nothing at all (checked in the event log); they stay at 14. Cause (verified by tracing the replay tick by tick): a script timing issue. Both are cut off by the scripted claim order at tick 650. The brigantine (captain 2) stops on its landing (47,2) at tick 618 and has 32 of 40 fetch ticks done when the claim replaces the stop; the galleon (captain 3) only reaches its landing (47,37) at tick 649, so its fetch never starts. The sloops stop at tick 593 and finish at tick 632. The script is left as is (a later claim would change the replay; not in T5 scope).
- `m1_generated_map` (map seed 14): 10 (3), 19 (1), 10 (3), 17 (2) then 14, 18, 6, 17 (places 3, 1, 4, 2) then 10, 18, 6, 17 (3, 1, 4, 2). T2: the generator makes a different map (beach wrecks, fish, inland treasure), so the scripted stops and sites differ; the per-captain moves (+4, -1, -4, 0) are the sum of different sites, with no single cause. T3: captain 1 14 to 10, explained in the T3 entry below (accidental Chebyshev-1 salvage of wreck 7 removed by the exact-landing rule). Captains 2 to 4 unchanged by T3.
- `m2b_fleet` (map seed 85): 4 (1), 0, 0, 0 then 5 (1), 0, 0, 0 then 5 (1), 0, 0, 0. T2: new generated map, so the player's script and route differ (duration 107 to 140 s); +1 from the different sites. T3: results identical; only the hash changed (dig stage waits `dig_ticks(walk)`, action state is in the hash).
- Unexplained in detail: the exact T2 deltas of `m1_generated_map` for captains 1 to 3 and the +1 of `m2b_fleet` are attributed only to "different generated map"; no per-event trace was made.

## 2026-12-06 M2c-T3 simulation rules (implementer choices)
- Replays `m1_basic_loop` (captains 1 and 4 +1: their beach-crate stops now fetch wood), `m1_generated_map` (captain 1 14 to 10: on main, from fish point (15,1), it was Chebyshev-1 from wreck 7 and salvaged it at tick 3348, +3 gold +2 fish; the exact-landing rule removes that accidental salvage; the beach-crate retarget is value-neutral and captain 1 never digs), `m2b_fleet` (results unchanged, hash differs: dig stage waits `dig_ticks(walk)`, action state is in the hash) re-recorded with reasons stored in each file. Reason: the sim rules and the state dict changed on purpose.
- `Ship.advance_action` also restarts the action when the ship's cell differs from the stored landing (not only on a new kind or target). Reason: a ship teleported or moved without the action being cleared must not keep progress; costs nothing for stopped ships.
- A ship that is not stopped clears any salvage, fetch or dig action in `SalvageSystem.run` (was: only when no target was found). Reason: same result, one rule.
- Crate default `landing` is `Vector2i.ZERO` (not `tile`), so tests and presentation fixtures that build a `Crate` by hand must set it; `Crate.from_dict` requires it. Reason: spec says `from_dict` rejects missing fields.
- `ScriptedVoyage.generated_commands` fetches the nearest beach crate (falls back to a fish point) in its second crate stage, so the generated replay covers a fetch.

## 2026-12-06 M2c-T2 map generation (implementer choices)
- Replays `m1_basic_loop`, `m1_generated_map`, `m2b_fleet` re-recorded with reason "M2c shore loot: beach wrecks and crates, fish patches, inland treasure": new map data (beach wrecks, fish points, beach crates, inland treasure) changes the maps and the state hash; scripts now sail to wreck landings. Basic loop values moved by about 1 gold; the generated and fleet voyages differ because the generator now makes different maps.
- `Wreck` (sim) gets `landing` now (required in `from_dict`), because the map-piece reveal needs it in T2; T3 adds the rest. The sim still treats `crate_points` as floating crates and still works wrecks from Chebyshev 1.
- `LandPath` walks only tiles listed in `map.islands` (so home islands are never walkable) and offers `land_tiles` and `steps_from` so the generator builds the land set and each beach's flood once. Reason: speed (1,000-seed validity test).
- Treasure landing beach is re-resolved whenever the treasure moves (`SitePlacer._free_beach`): the nearest free beach at that moment (other landings and harbour docks as they are then). After the hill climb `_repick_treasure_beaches` re-picks every spot's beach once, in spot order, as the nearest free one at that moment (a beach freed by a later spot is not offered to an earlier one; accepted reading of the spec); the result is kept only if `_layout_ok` and the fairness limit still hold, otherwise the old beaches stay (deterministic, no rng). `_layout_ok` rejects a harbour swap that makes a landing too close to a dock. Treasure tile equal to a wreck tile is rejected.
- `MapValidator` splits site cells into landings (shared-landing rule) and other cells (distinct-tile rule), so a clash is reported once. Messages say "landing", "fish point", "beach crate".
- `FleetVoyage` picks its second wreck among wrecks with enough gold to reach the ship price (the new maps have less gold near the player). `ValidMapBuilder` carries all beach tiles on one extra island per quadrant (ids 12 to 15, tiles not contiguous) to stay within the island count.
- `RETRY_SEED` in `test_map_generator.gd` re-pinned from 1102 to 47 (generation changed).

## 2026-12-06 M2c starting numbers (orchestrator choice, tune in Playtest 1b)
- Beach wood crate fetch: 2 s (40 ticks). Reason: 1 wood is worth less than a 3 s wreck, but a stop must cost more than sailing over a crate.
- Wreck salvage: 3 s, unchanged. Reason: the existing rule; the boat is only drawn.
- Dig: 3 s base plus 0.5 s per land tile walked, charged each way (1 s per tile of distance); at most 8 tiles, so 3 s to 11 s. Reason: beach treasure keeps today's 3 s, deep inland costs a clear extra trip.
- Counts: 6 to 10 fish patches, 8 to 12 beach crates. Reason: about the old 12 to 20 floating crates in total.
- A ship works only while stopped exactly on the landing cell (no longer Chebyshev 1 for wrecks). Reason: the owner's "the ship stops on the sea beside them"; a one-cell-off stop no longer salvages. Orchestrator choice.
- Crate respawn 15 s (wood and fish), unchanged. Details: `docs/specs/m2c.md`.

## 2026-12-06 Token-saving workflow (owner)
- `docs/status.md` is the orchestrator's starting point; finished milestones' implementation choices move to `decisions-archive.md`; the kickoff reads only the needed parts of `design.md`; a fresh session per milestone; findings go back to the same implementer; reports under 40 lines; full reviews with mutation probes for `src/` rules, lightweight blocker-only reviews for presentation, tools and docs. Reason: the orchestrator's context and cold agent starts were the main token costs; reviews and green tests stay mandatory. Decided by: owner (orchestrator's proposal).
- `tools/test.sh` runs are delegated to a Haiku subagent or a bash command that returns only the summary line, so verbose GUT logs stay out of Opus's and Sonnet's context. Decided by: owner.
- Clear points: the orchestrator cannot clear its own context, so after every 2-3 merged tasks, at session splits and at milestone ends it updates `status.md`, copies the kickoff prompt to the clipboard and tells the owner to /clear and paste. Decided by: owner.
- Opus writes little: orchestration messages under 15 lines; Sonnet writes specs, code and docs from bullet points. Reason: Opus output tokens were the largest cost. Decided by: owner.
- Session splits: Start a fresh session per milestone—or mid-milestone right before presentation/capture tasks—using docs/status.md as the handoff. Decided by: owner.
- Review depth by risk: full Opus review with mutation probes only for core invariants (determinism, economy, combat in `src/sim/` and `src/core/`); Sonnet does lightweight reviews of routine state plumbing, presentation, tools and docs, escalating to Opus if a check fails. Decided by: owner.
- M2b T4 and T5 run as one task. Reason: closely linked, saves one agent start-up. Decided by: orchestrator.

## 2026-12-06 Shore loot, new milestone M2c (owner)
- New milestone M2c Shore loot between M2b and M3. Reason: the AI (M3) must score loot where it really lies, and balance should not be done twice; Playtest 1b then covers fleet and shore loot together. Decided by: owner.
- Land loot is fetched from the shore: wood crates and wrecks lie on beach sand at the water's edge; the ship stops on the sea beside them while a small boat fetches the loot. Treasure may lie inland; a boat lands the crew on the nearest beach and they walk to the X, dig and walk back, so inland spots take longer. A boat also rows ashore to raise a claim flag. Fish stay as floating crates at sea, collected by sailing over them. Reason: realism, and the sea is left for sailing, fighting and fishing. Decided by: owner.
- Fish are drawn as 2 to 3 small fish bobbing and drifting in place (a fish-rich patch of water), not as a crate. The rule is unchanged: sail over the patch to take 1 fish; it respawns. The pirate pack has no fish, so they reuse the fish already drawn in code on the M2 fish crate (`VoyageArt._draw_fish`), recoloured silvery with a darker outline (owner). Part of M2c. Decided by: owner (drawing approach: orchestrator).
- Home port look (M2c, placeholder until a proper port drawing, likely with the M5 buildings): the home dock is drawn as a two-piece pier reaching from the dock up onto the beach, with a stack of 1 to 3 cargo crates on the beach beside it (placed deterministically from the map). Collectable wood crates never spawn on home islands, and the decorative stack is darker and touching, so it cannot be mistaken for loot. Decided by: owner (loot confusion guard: orchestrator).
- Boats and crew are presentation only; the ship's stop timer is the simulation rule (real crew units no earlier than M7). Reason: much less work, same choices for the player. Decided by: owner (orchestrator's recommendation).
- Partly salvaged wrecks still keep what did not fit (unchanged). Confirmed by: owner.

## 2026-12-06 M2b Fleet (owner's answers and orchestrator's choices)
- A ship costs 10 gold, paid from the buying ship's purse; spent gold is gone and does not count for ranking. Reason: reachable with 2 to 3 wrecks or a treasure, but a real trade-off; tune in M3. Decided by: owner.
- Only sloops can be bought in M2b; the shipyard (M5) may add bigger classes at higher prices. Decided by: owner.
- Buying: a Buy button shows when the selected ship is stopped on the dock of a harbour island its captain holds; it is greyed out if the purse is short or the fleet is full. The new ship waits beside that dock; selection stays on the buyer. Decided by: owner.
- Ships get their own ids from the voyage id allocator: captains first (ids 1..N, unchanged), then the starting ships in slot order, then bought ships. Every system iterates ships by ship id, so contested crates, wrecks and claims go to the lower ship id (the same order as before for one ship each). Reason: stable, deterministic, keeps old outcomes. Decided by: orchestrator.
- Ship orders (sail to, claim, cancel, buy) carry a ship id and are rejected unless the ship belongs to the issuing captain. Replay format version 2; the two M1 replays are re-recorded, not migrated (their results must not change). Decided by: orchestrator.
- A bought ship appears on the first free sea cell beside the dock (N, E, S, W, then NE, SE, SW, NW), or on the dock if all are taken, with the buyer's heading, empty and without orders. Reason: the buyer sits on the dock, and two ships on one spot would read as one. Decided by: orchestrator.
- A captain's fog is revealed by all its ships, and a rival is visible if any of the viewer's ships sees it. Decided by: orchestrator (follows the design: vision per ship).

## 2026-12-06 Playtest 1 feedback (owner)
- Vision becomes an octagon of radius 5.5 (flat sides facing up, down, left and right) for both fog and rival visibility. Reason: the owner still saw spikes on the circle's edge and asked for a straighter edge. Decided by: owner.
- Tapping the minimap moves the camera to that spot on the map (the camera stops following; Recentre brings it back). The whole-map overview opened from the minimap is removed. Reason: the owner expected the tap to go there, not open a "medium map". Decided by: owner.
- Home islands become proper islands with grass inside them: about 12 to 18 tiles instead of 3 to 5 sand tiles. Reason: a tiny islet as a home port felt wrong; small islands and reefs elsewhere stay. Decided by: owner (size chosen by orchestrator).
- Home island implementation: docks move to 6-8 tiles from each edge (were 4-6) so the corner side of the dock holds a 12-18 tile island with grass inside; home-island rock chance is 0 so grass is guaranteed (at least 2 tiles, retried up to 30 times per island). Map sizes unchanged. The generated replay was re-recorded with `--generated` (its script follows the new map's sites). Reason: smallest change that fits an island with an interior. Decided by: implementer.
- Fleet comes before M3 as a new milestone, M2b Fleet. Each captain starts with one sloop and may buy more during a voyage at a harbour island they have claimed, paying with gold on board, up to 3 ships. The player taps a ship (or its icon in a ship strip) to select it and then taps to order it; ships without orders wait. Reason: directing several ships is more interesting than following one, and the AI (M3) and paint shots must be built for fleets from the start. Decided by: owner (orchestrator's recommendations accepted).
- Zoom range and map size may grow later, once several ships share the map; revisit at the next playtest. Decided by: owner.
- Home land keeps the 2-tile edge margin like all land (no one-tile channels behind a home island where crates or wrecks could spawn). Decided by: orchestrator.
- Crate points keep at least `MapRules.LOOT_DOCK_MIN_CHEBYSHEV` (2) from every home dock, like wrecks and treasure; the validator checks it. Reason: a crate in the port's tap area could not be targeted. Decided by: orchestrator.
- Going home by tap requires tapping the home port (the dock or a cell next to it), not anywhere on the home island; the rest of the island behaves like other land. Reason: later an island may hold treasure or several ports. Decided by: owner.
- Fog is "sea mist", an opaque soft blue-grey (#8FA3B3) with only smooth, faint variation; old chart and dark storm stay selectable in `FogStyle`. HUD panels get a dark blue fill and a light border so they never merge with the fog. Reason: black fog merged with the dark HUD panels; the owner preferred the grey but found the first, blocky grain distracting. Decided by: owner.
- All art stays a placeholder that can be swapped later; it lives only in `presentation/`. Decided by: owner.

## 2026-12-05 Agent scripts must fail closed
- Every script an agent writes (probes, mutation runners) uses `set -euo pipefail`, `cd <dir> || exit 1` and absolute paths only. Reason: a reviewer's script with a garbled `cd` ran in the owner's main checkout, because agent shells start there. Decided by: orchestrator.

## 2026-12-05 M2 scope (owner's answers)
- A treasure spot known to the player shows through fog (map and minimap) and tapping it sails to its access tile, even unexplored. Reason: that is what a map piece is for. Decided by: owner.
- The fog outline is rounded by a shader (threshold over the filtered mask); the reveal rule stays as it is. Reason: the owner noticed spikes at the four tips of the revealed circle. Decided by: orchestrator, prompted by the owner.
- A claim flag (or white unclaimed pennant) stands on the island tile nearest its dock and shows exactly when that tile is explored. Reason: simplest rule that never draws a flag hidden under fog. Decided by: orchestrator (reviewer's finding).
- Unexplored fog is fully opaque; only its edge is soft. Reason: the spec's 85% let island shapes show through, leaking the map. Decided by: orchestrator.
- Terrain is drawn with 32 px quarter tiles chosen from each corner's neighbours. Reason: whole Kenney tiles drew strip ends and thin strips (about 17% of land) as flat squares; the pack has corner and edge pieces but no concave sea corner, which stays plain sand. Decided by: orchestrator (reviewer's finding).
- Accepted: a tap on fogged land gives "nearest sea" while fogged sea gives SailTo(cell), so a tap hints land from sea. Reason: SailTo onto land would be rejected anyway, and the player cannot see the difference before tapping. Decided by: orchestrator (reviewer's nit).
- Rivals sit at their home docks in M2; AI comes in M3. Reason: Playtest 1 is about sailing feel and map size. Decided by: owner.
- Explored tiles show terrain, crates, wrecks, claims and known treasure live; rival ships show only within the player's 5-tile vision (same measure as the fog). Decided by: owner.
- Playtests start from a plain debug start panel (3 or 4 captains, 5/10/15 min, seed or random, restart); the end of a voyage shows a minimal results overlay. The real mode picker and end screen stay in M4. Decided by: owner.
- Within the design (orchestrator): landscape only; the player is slot 0; captain colours by slot red, blue, green, yellow; default zoom about 20 x 11 tiles; fog drawn as a soft dark tint, no art; full M2 spec in `docs/specs/m2.md`. Decided by: orchestrator.
- Tapping a known treasure X goes to dig before the harbour-island claim rule. Reason: the more specific target wins; the first spec order made the X on a harbour island claim the island. Decided by: orchestrator.

## 2026-12-05 Agents work in their own git worktrees
- From M1 T3 on, each implementer works in its own git worktree (in the session scratchpad) on its task branch; the repo folder stays on `main` and changes only when reviewed work is merged. Reason: agents checking out task branches in the shared folder moved the owner's other windows off `main`, and parallel tasks would collide. Decided by: owner (proposed by orchestrator).

## 2026-12-05 M1 rules (owner's answers)
- A cargo slot holds 1 wood or 1 fish. Gold is carried in an unlimited purse that does not use slots (it can still be lost later, like cargo). Reason: keeps the sloop's go-home choice sharp. Decided by: owner.
- For ranking, wood, fish and gold are each worth 1. Reason: simple; tune at M3 balancing. Decided by: owner.
- Treasure spots start hidden. About a third of wrecks hold a map piece that reveals the nearest spot to the salvager only. Bottles (M4) and the map maker (M5) will use the same reveal. Decided by: owner.
- Rivals can take a claimed island by docking at it for 3 s, like a first claim. Decided by: owner (proposed by orchestrator).
- Claimed-island income is banked directly, so it cannot be lost to paint. Decided by: owner (proposed by orchestrator).
- Captains who tie on banked value share the better placement and its bonus. Decided by: owner (proposed by orchestrator).
- Cargo still on board when the timer runs out is lost. Decided by: owner (proposed by orchestrator).
- Banking takes time: a ship stopped at its home dock unloads one item every 0.5 s (each cargo slot is one item, the gold purse is one item); leaving early keeps the rest on board. Reason: lets the home dock become congested later. Decided by: owner.
- Dock work goes first: a stopped ship banks at its home dock, or claims an island it was ordered to claim, before any automatic salvage or digging. Reason: explicit orders should feel responsive; a ship parked at home beside a wreck must not loop salvage-bank. Decided by: owner.
- Wrecks and treasure access tiles are at least 2 tiles (Chebyshev, so never adjacent) from every home dock and harbour-island dock; the validator enforces it. Reason: no free, riskless hauls at a dock. Decided by: owner.
- Fairness fallback: if the generator needs too many retries or makes samey maps under the strict rule, fairness may instead ignore each dock's 1 to 2 worst sites among its nearest loot sites (so one far-off site does not fail a map), accepting that some maps are slightly less fair. The orchestrator may switch without asking again and reports it. Decided by: owner.
- Map fairness: for each home dock, the mean sea-path distance to its nearest 6 loot sites (wrecks, treasure, claimable island docks); the largest mean is at most 1.15 x the smallest. Decided by: owner.

## 2026-12-05 Crew morale deferred to M7
- Crew morale (rises with banking, raids and trade; falls while scrubbing paint or being hit; affects reload, salvage and claim speed; possibly tied to the tavern and fish) is a stretch goal for M7, not version 1. Reason: paint already slows a painted ship, so morale would double the penalty and add balancing and screen clutter before the core voyage is playtested. Decided by: owner.

## 2026-12-05 Paint stays until cleaned
- Paint coverage replaces the timed "fouled" effect: each hit adds 25% coverage, slowing the ship 10% per 25%; the crew scrubs it off slowly at sea (25% per 20 s) and fully in 3 s at the home dock; 100% coverage drenches the ship, then drops to 75%. Reason: the visible paint and the rule become the same thing, and heavy paint gives a reason to sail home. Decided by: owner.
- Paint is drawn as glossy, dripping slime from a per-ship paint mask and a shader, with splash and mist particles, cleaned off in patches. Reason: owner's request; needs no extra art. Decided by: owner.

## 2026-12-05 Project set up
- Godot 4, GDScript only, 2D. Reason: one codebase for iOS, Android, web and desktop; GDScript is required for web export. Decided by: owner.
- Logic in `src/` separate from `presentation/`, command-based and deterministic, so presentation is swappable and networking can be added later. Decided by: owner.
- Art: Kenney pirate pack (CC0), copied into `assets/kenney_pirate-pack/`. Decided by: owner.

## 2026-12-07 M3-T9 Personalities (start values, for owner review)
- Weight sets as in docs/specs/m3.md T9, replacing the expansion placeholders. Special rules live in the sets: raid_min_port_distance (Explorer 12), raid_rival_port_bonus (Opportunist 1.5, rival port = rival home dock or rival-held island dock within 8 tiles), chase_richest (Bully).
- EXPLORE: frontier cells on a 4-tile grid; new cells = 4 per unrevealed probe 4 tiles away; value = new cells / 10 x explore weight. Personality.DEFAULT has explore 0.
## 2026-12-07 M3-T10 Difficulty (spec values kept)
- Easy 20 ticks / 1.2 tiles / 25%; Normal 10 / 0.6 / 10%; Hard 4 / 0.2 / 3%. Decisions run every 10 ticks, so Hard (4) and Normal (10) both act at the next decision; Easy waits two. Second-best is drawn only when a new choice takes effect (not every decision) to avoid order flip-flopping. A held order is dropped at once if its target vanished or another ship took it. Aim offset is uniform on a disc, sent in `TargetCommand.aim_offset`.

## 2026-12-07 M3-T11 Wiring (orchestrator choices, for owner review)
- The spec's `VoyageRunner` is `AiVoyage` (`src/ai/ai_voyage.gd`) because `presentation/voyage/voyage_runner.gd` already has that class name. The setup is not a `Voyage.create_from_seed` argument (sim must not know the AI): `VoyageSetup` (`src/ai/voyage_setup.gd`) is the plain list of `{controller, personality, difficulty, name}`, validated by `VoyageSetup.error`; `AiVoyage.create_from_seed` takes it. `Voyage` is unchanged, so an all-human voyage and the three old replays are identical (asserted).
- The live game (`Main.start_voyage`) uses `VoyageSetup.default_setup`: slot 0 human, rivals Trader, Bully, Turtle at Normal in slot order (2 rivals for 3 captains). The AI seed is the sim seed. A start-panel choice of personality and difficulty comes with M4.
- New replay `m3_ai_voyage` (map seed 85, sim seed 5, 10 min, 4 captains, 3 AI, idle human): captain values 44 / 113 / 150 / 149, places 4 / 3 / 1 / 2 (captain 1 is the idle human). Recorded with `record_replay.gd --ai`; plays back without the AI. No existing replay was re-recorded.

## 2026-12-08 M4-T3 Replays re-recorded (bottles and catch-up in hash)
- Reason: `VoyageState` gains `bottles`, `next_bottle_id`, `next_bottle_tick`, `bottle_rng`, `leaders`, `trailing`, so every final hash changes. `state.rng` is not drawn by M4 code, so merchant timing is unchanged.
- Per-captain values and places are identical before and after for all four replays (no script ship sailed over a bottle that had something to reveal): m1_basic_loop 32/19/24/34 (places 2/4/3/1); m1_generated_map 26/33/28/31 (4/1/3/2); m2b_fleet 13/12/0/14 (2/3/4/1); m3_ai_voyage 44/113/150/149 (4/3/1/2).
- Spec follow-through: bottle band distance uses cell centres of the ship cell (found in review); the 3-to-8 band and the fallback to an ordinary bottle (6 tiles from every home dock) are as in docs/specs/m4.md T3.

## 2026-12-09 M4-T4b Replays re-recorded (event plan in hash)
- Reason: `VoyageState` gains `event` (the planned `VoyageEvent`, or null), drawn in `Voyage.create` from its own generator (`seed ^ EVENT_SALT`), so every final hash changes. `state.rng` is not drawn, so merchant timing is unchanged.
- Re-recorded with `--rerecord` (same commands). Per-captain values and places are identical before and after for all four replays: m1_basic_loop 32/19/24/34 (places 2/4/3/1); m1_generated_map 26/33/28/31 (4/1/3/2); m2b_fleet 13/12/0/14 (2/3/4/1); m3_ai_voyage 44/113/150/149 (4/3/1/2).
- Event structure: `EventSystem` dispatches by kind inline (fog bank has no begin/tick/finish work; it is read through `FogBank`; the reveal has only `begin`). Every direct `FogSystem.in_vision` caller goes through the bank-aware path (`Visibility.ship_sees`, `FogSystem.reveal`); `BottleSystem` watcher check now uses `Visibility.ship_sees`. No presentation or AI code reads `VISION_RADIUS` directly.
