# Status

The orchestrator's starting point and the handoff between sessions. Keep it short
(under 40 lines) and update it whenever a task merges, a milestone ends or the
owner decides something. Start a fresh session per milestone—or mid-milestone right before presentation/capture tasks—using docs/status.md as the handoff.
Before a split, make sure the task table and the notes say exactly what is in flight.

**Updated:** 2026-12-06

## Milestones
- Done: M0 Setup, M1 Simulation core, M2 Playable voyage (Playtest 1 and its fixes done).
- Done: M2b Fleet (2026-12-06; spec `docs/specs/m2b.md`, reviews `docs/reviews/m2b.md`).
- **Current: M2c Shore loot, Session 1** (plan below; spec not written yet). Then Playtest 1b, then M3.

## Tasks (loop)
States: todo, doing, retry, done, failed. Review: full-opus or light-sonnet. The orchestrator fills this for M2c.

| id | state | model | review | task |
|---|---|---|---|---|
| M2c-T1 | done | sonnet | full-opus | Write `docs/specs/m2c.md` from design.md "Loot" and decisions.md 2026-12-06 (Shore loot), following the M2c Session 1 plan below: placement rules, beach-crate fetch, beached-wreck salvage, inland dig = base + seconds per tile walked (pick starting numbers, log them in decisions.md), OrderPicker tap targets, state presentation needs (landing cell, target tile, action progress), replays to re-record. Name files and test names per task. Docs only. |
| M2c-T2 | done | sonnet | full-opus | Map generation per `docs/specs/m2c.md`: beach crates and wrecks on sand beside the sea, fish patches at sea, inland treasure with a landing beach, no wood crates on home islands; validator, fairness and dock-distance rules cover them; tests in `tests/unit/map`. Also fix the map-piece reveal (`SalvageSystem._finish_wreck` and `FleetVoyage._revealed_spot` use `wreck.landing`). Also update the scripts it breaks (`scripted_voyage.gd`, `fleet_voyage.gd`) and re-record the replays it breaks, with a logged reason, so `tools/test.sh` passes at the merge. |
| M2c-T3 | done | sonnet | full-opus | Simulation rules per the spec: beach-crate fetch, beached-wreck salvage, inland dig time, fish by sailing over; expose landing cell, target tile and action progress in state; tests in `tests/unit/sim` (edges: interrupted actions, timers). Also update the scripts it breaks and re-record the replays it breaks (`m1_basic_loop`, `m2b_fleet`), with a logged reason, so `tools/test.sh` passes at the merge. |
| M2c-T4 | done | sonnet | light-sonnet | `OrderPicker` per the spec: tapping a beach crate, beached wreck or inland treasure sails to the right sea cell; tests. |
| M2c-T5 | done | sonnet | light-sonnet | Check the replay results after T2 and T3 (they update the scripts and re-record the replays they break, with logged reasons); explain old vs new outcomes in the reason log. Then write the Session 1 summary in the notes; Session 2 (presentation) is a fresh interactive session. |
| M2c-T6 | done | sonnet | light-sonnet | Boat drawing: boat for claiming and for fetching beach crates and wrecks, using `action_landing` and `action_total_ticks`. Presentation only. |
| M2c-T7 | done | sonnet | light-sonnet | Crew walking to inland treasure and back (`action_tile`, action progress). Wrecks drawn lying on the beach. |
| M2c-T8 | done | sonnet | light-sonnet | Silvery bobbing fish with a darker outline (reuse `VoyageArt._draw_fish`). Home pier in two pieces up onto the beach, with a stack of 1-3 darker crates. |
| M2c-T8b | done | sonnet | light-sonnet | Owner feedback (Playtest look): the rowing boat must turn around (flip heading) on the return leg to the main boat; it currently keeps its outward heading. Presentation only. |
| M2c-T8c | done | sonnet | light-sonnet | Owner feedback: fish need more movement (wider bob, slow drift, tail wiggle), deterministic from tick/id, presentation only. |
| M2c-T8d | done | sonnet | light-sonnet | Owner feedback (screenshot `/Users/roger/Documents/screenshots/Screenshot 2026-12-06 at 19.30.50.png`): island coastline is drawn in rectangular blocks; the outline and the sand/shore bands jump at block borders (top, right notch, bottom left and right). Make the coast edge continuous (one outline path or a shared, position-based wobble so neighbouring chunks agree), for every island incl. home islands. Presentation only; add a test if a pure helper is extracted. |
| M2c-T8e | done | sonnet | light-sonnet | Owner feedback (screenshot `/Users/roger/Documents/screenshots/Screenshot 2026-12-06 at 19.50.26.png`): the home pier and dock are drawn as two separate pieces floating in the water. Draw one connected structure in two parts, like the owner's purple circle: (1) a land-to-dock piece starting on the beach sand and reaching the water's edge, then (2) a piece continuing out into deeper water where the boat moors (match the sim's dock/mooring cell). Keep the 1-3 darker crates (owner likes them) on the beach end or on the piece going out (boats load and unload there; either is fine); keep the flag unless it clashes. Presentation only. |
| M2c-T9 | done | sonnet | light-sonnet | Run `tools/capture.sh` on a scripted replay showing beach fetches and a crew walk. Write the M2c report and the Playtest 1b handoff in `status.md`. Leave frame inspection to the supervisor (note frame paths). |
| M2c-T10 | done | sonnet | light-sonnet | Owner asked to see the crew. `captures/m2c_crew_dig` shows a beach-crate fetch, not a dig, and no crew was seen walking to inland treasure. Find a replay tick range where a ship digs inland treasure (find the dig action in `m1_generated_map` or a scripted voyage; fix the start tick), re-capture it, and verify frames show the crew walking out and back. If no crew is drawn, fix the presentation (`action_tile`, action progress). Report the exact frame numbers that show the crew and the main frame paths. Presentation/tools only. |

The auto-loop (`tools/run_milestone.sh`, rules in CLAUDE.md) exists and is being piloted on M2c Session 1; compare its token use (`docs/loop-log.md`) with interactive sessions.

## M2c plan (owner-approved, two sessions)
**Session 1: spec, simulation and tests (`src/`)**
- Write `docs/specs/m2c.md` from `design.md` Loot and `decisions.md` 2026-12-06; pick starting numbers for the beach-crate fetch time and the seconds per tile walked to inland treasure (orchestrator choices, logged).
- Map generation: wood crates and wrecks on beach sand beside the sea; fish patches at sea; treasure may lie inland with a landing beach; no wood crates on home islands. Validator, fairness and dock-distance rules cover the new placements.
- Rules: beach-crate fetch, beached-wreck salvage, inland dig time = base + walk; fish still taken by sailing over.
- Tap rules (`OrderPicker`): beach crate, beached wreck and inland treasure sail to the right sea cell.
- Expose what presentation needs to draw boats and crew without changing `src/` later (landing cell, target tile, action progress).
- Re-record `m1_generated_map` and `m2b_fleet` with a reason; adjust the fleet script if its loot moved.
- Review: full Opus review with mutation probes (economy rules). Merge when `tools/test.sh` passes.

**Session 2: presentation, capture, Playtest 1b handoff (fresh session from this file)**
- Draw: the boat for claiming and for fetching beach crates and wrecks; crew walking to inland treasure and back; wrecks lying on the beach; silvery bobbing fish with a darker outline (reuse `VoyageArt._draw_fish`); the home pier in two pieces up onto the beach with a stack of 1-3 darker crates.
- Lightweight Sonnet diff review; `tools/test.sh`.
- Done check: a captured replay shows a boat fetching beach loot and crew walking to treasure; the orchestrator inspects the frames. Then the M2c report and hand off to Playtest 1b (fleet control and shore loot).

## Open questions for the owner
See `docs/questions.md` (Open). None block M2b.

## Notes for the next session
- M2c-T1 done: spec `docs/specs/m2c.md` (Opus-reviewed, 2 rounds). T2 also fixes the map-piece reveal (`wreck.landing`) and re-records the replays it breaks; T3 builds on T2's `salvage_system.gd` edit.
- M2c-T2 done (929 tests, Opus review 2 rounds): `BeachCrateSite`, `LandPath`, `BeachScan`, `TreasureOptions` in `src/map`; sim `Wreck` has `landing`, reveal uses it. Sim still treats `crate_points` (now fish) as floating crates and works wrecks from Chebyshev 1; T3 changes both. Two scripted-voyage targets are beach landings that do nothing until T3. Replays `m1_basic_loop`, `m1_generated_map`, `m2b_fleet` re-recorded; `FleetVoyage` now picks a second wreck with enough gold for the ship.
- M2c-T3 done (962 tests, Opus review 1 round + fixes): ships work only stopped exactly on a landing cell (wreck, then beach crate, then treasure; lower id wins ties); fish only by sailing over; dig = `SimConstants.dig_ticks(walk_tiles)`; `Ship` exposes `action_total_ticks`, `action_landing`, `action_tile` in snapshot/hash; SailTo/Claim clear the action. Replays `m1_basic_loop`, `m1_generated_map` (captain 1 14->10: lost accidental Chebyshev salvage), `m2b_fleet` re-recorded; T5 checks them.
- M2c-T4 done (971 tests, Sonnet review approve, 2 nits skipped): `OrderPicker` taps known treasure (tile or beach) -> `access`, wreck with loot -> `landing`, present beach crate -> `landing`; fogged wrecks/crates and respawning crates fall through.
- M2c-T5 done (971 tests, Sonnet review approve): old vs new replay results explained in `decisions.md` (M2c-T5 entry). In `m1_basic_loop` the brigantine and galleon never fetch their beach crate: the scripted claim at tick 650 cuts them off (script left as is).
- **Session 1 summary:** M2c `src/` work is complete: spec, map placement (beach crates/wrecks, fish, inland treasure), sim rules (exact-landing fetch/salvage/dig, fish by sailing over, action state exposed), OrderPicker taps; all replays re-recorded with reasons. Next: **Session 2 (presentation, capture, Playtest 1b handoff) in a fresh interactive session** from this file; plan above.
- Loop note: in the T5 retry the shell could not run test.sh or git inside a /tmp worktree (permission patterns need the repo cwd); tests ran on the staged merge in the repo folder instead.
- M2c-T6 done (977 tests, Sonnet review approve, 4 minor/nits skipped): `BoatTrip` (pure, tested in `tests/presentation/voyage`) gives an out/wait/back trip to `action_tile` (fetch, salvage) or the flag cell (claim); `BoatView` child of `ShipView`; `LootVisibility.flag_cell` public. Boat rows back stern-first (cosmetic, for Playtest 1b).
- M2c-T7 done (983 tests, Sonnet review approve): `CrewTrip` (pure) + `CrewView` (child of `ShipView`): crew walk `LandPath` beach->X in the first 40% of the dig, dig 20%, walk back 40%. Beached wrecks are drawn tilted and weathered (`LootLayer.WRECK_TILT`). Not covered: `path_for` on a real state (small test gap).
- M2c-T8 done (987 tests, Sonnet review approve): fish texture is silvery with a dark outline and no box (`VoyageArt.crate_texture("fish")`), bobbing in `LootLayer._process`; home pier is two pieces with 1-3 darker crates (`dock_crate_count` by cell).
- Loop permissions: the shell allows git and `tools/test.sh` only from the repo folder (`timeout 900 tools/test.sh > file` works; adding `; echo`/`grep` in the same command needs approval). /tmp worktrees and `git -C` are blocked, and subagents cannot run git or tests at all. Working way: implementer writes files, orchestrator brings them onto a task branch in the repo folder, tests, commits, merges. Stale worktrees `/tmp/tt-scratch/m2c-t5`, `m2c-t6`, `.worktrees/m2c-t6` (branch `m2c-t6-retry`) and branch `m2c-t6` are left over; the owner can remove them (`git worktree remove` is denied to the loop).
- The claim stays 3 s; the boat is drawn only. Details of every M2c look are in `decisions.md` 2026-12-06 (Shore loot).
- M2c-T8b done (988 tests, Sonnet review approve): `BoatTrip.is_returning/heading` flip the boat by PI on the return leg. Boundary tests skipped (nit).
- M2c-T8c done (989 tests, Sonnet review approve, 1 nit skipped): fish bob 0.15 tiles, drift 0.2 tiles and tail wiggle (rotation), all from time and key hash (`LootLayer.fish_drift/fish_wiggle`).
- Stretch idea (owner, 2026-12-06, not scheduled): when a boat unloads at the home mooring, crates appear on the outer pier piece and fade after a while to make room for the next unload. Presentation only, driven by the existing banking/unload event; no `src/` change expected. Ask the owner before scheduling.
- M2c-T8d done (998 tests, Sonnet review approve): `CoastShape` (pure, tested) + `CoastLayer` draw each island coast as one smooth outline under the tiles; `TerrainTiles.is_coast_tile` quarters are left empty. Lakes inside islands would draw as sand (generator makes none). Loop shell note: tests need log in `.godot/test.log`; capture.sh works plain.
- M2c-T8e done (999 tests, Sonnet review approve): `LootLayer.pier_direction` points the two-piece pier from the dock toward adjacent land; land piece on the sand with 1-3 crates, sea piece toward the mooring; flag at the join (check in T9 capture).
- M2c-T9 done (captures only, no code change): 120 frames each at 20 fps, speed=1, camera on slot 0 (ship 5), in `captures/` (git-ignored), made with `tools/capture.sh res://presentation/capture/replay_capture.tscn 120 captures/<name> replay=... start_tick=... speed=1`. `captures/m2c_crate_fetch` (m2b_fleet, start 260: beach-crate fetch from tick 279), `captures/m2c_crew_dig` (m1_generated_map, start 3190: crew walks to inland treasure and back, dig ticks 3208-3247), `captures/m2c_wreck_salvage` (m1_generated_map, start 790: beached-wreck salvage, ticks 805-864). Frames not yet inspected: supervisor to check them, including the pier flag at the join (T8e).
- **M2c report / Playtest 1b handoff:** M2c is complete (shore loot in `src/`, presentation, owner look fixes T8b-T8e; 999 tests). Next: Playtest 1b (owner plays fleet control and shore loot), then M3. Open for the owner: the pier-crates fade stretch idea; boat rows stern-first (cosmetic).
- M2c-T10 done (999 tests): the T9 `m2c_crew_dig` capture was wrong (it showed a different action). Digs by camera ship 5: `m1_basic_loop` tick 1575 (100 ticks) and `m2b_fleet` tick 279 (60 ticks); in `m1_generated_map` ships 6 and 8 dig at 1367/1372. Found and fixed: the crew were hidden under the known-treasure X (z-order). Capture `captures/m2c_crew_dig3` (m1_basic_loop, start_tick=1565, speed=1, 130 frames): crew walking out ~frames 15-45 (main frame 30), digging at the X ~50-70 (main frame 60, small figure on the X), walking back ~72-105 (main frame 90), all as `captures/m2c_crew_dig3/frame000000NN.png`. Old dirs `m2c_crew_dig` and `m2c_crew_dig2` can be deleted (the loop shell denies rm). The crew figure is small next to the X (cosmetic; the owner may want it bigger).
- Playtest 1b watch item (owner, 2026-12-06): owner's first playthrough saw only beach treasure, no inland X. Inland is allowed by the spec but not guaranteed; frequency unchecked. Revisit only if the owner sees it as a problem (count inland treasure over seeds, then ask about raising the share).
