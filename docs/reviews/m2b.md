# M2b reviews

Every task is reviewed by an Opus agent that did not write it. Severity:
blocker, should-fix, nit. Spec: `docs/specs/m2b.md`.

## T1 Ship ids and per-ship orders
### Round 1 (Opus reviewer): approve, no blockers; 769/769; 9 mutation probes, 8 caught
Per-captain replay results checked unchanged against main (basic loop 25/1, 15/3, 15/3, 18/2; generated 10/3, 19/1, 10/3, 17/2). Narrowed to correctness, determinism and edge cases at the owner's request.
| # | Severity | Finding | Outcome |
|---|---|---|---|
| 1 | should-fix | Unknown-captain test also left a captain shipless, so removing the unknown-captain check went uncaught | Sent back: third ship pointed at captain 77 |
| 2 | should-fix | `_fleet_is_valid` accepted ids <= 0 and a ship id equal to a captain id | Sent back: start at 0, reject shared ids, tests |
| 3 | nit | Non-ship rejection's ship_id -1 unasserted | Sent back |
| 4 | note | Presentation still keyed by captain id (runner smoothing, ship views, toasts, HUD, route, minimap, input) | For T3/T4 |
### Round 2: all fixed (771/771). Orchestrator checked the fix diff; merged; tools/test.sh passes on main.

## T2 Buying ships
### Round 1 (Opus reviewer, lightweight diff review at the owner's request: blockers only, max 5): 809/809
Reason order, ownership, price, cap, placement order and occupancy, id allocation, same-tick buyers and layering all checked correct. Spec corrected: "the buyer's claim action continues" was impossible (buying needs ownership); the tests show that salvage and a claim order for another island survive instead.
| # | Severity | Finding | Outcome |
|---|---|---|---|
| 1 | blocker | `ship_bought` event stored `cell` as a Vector2i, not `[x, y]` like every other event (not JSON or plain-dict safe, rule 6) | Sent back |
### Round 2: fixed (809/809). Orchestrator checked the fix diff; merged; tools/test.sh passes on main.

## T3 Selection, orders and ship views
### Round 1 (Opus reviewer, lightweight: blockers only): approve, no blockers; 838/838
Checked: a tap on an own ship never orders; orders and cancel use the selected ship id; rivals not selectable; new ships start at their spawn; views keyed by ship id and added on any `ship_bought` (rival ships hidden until seen); camera follows the selection; layering intact. The "command the voyage refused (tick 0)" warning in the log comes from `test_refused_source_commands_are_counted`, which does this on purpose (already on main). Remaining `first_ship_of` uses are intended (selection fallback, toast fallback, capture previews for T5). Merged; tools/test.sh passes on main.

## T4+T5 Ship strip, buy button, HUD; fleet replay and capture (one task)
### Round 1 (Sonnet reviewer, lightweight: routine presentation and replay fixture): approve, no blockers; 871/871
| # | Severity | Finding | Outcome |
|---|---|---|---|
| 1 | should-fix | GUT orphans (6, 18, 30) in HUD/strip tests, none on main (queue_free'd strip buttons) | Sent back: freed at once, pressed-button test awaits a frame; 0 orphans |
| 2 | note | `hud_preview` sets claim owner, position and purse directly | Accepted: capture-scene setup, same as `loot_preview` and `loot_zoom1` |
Orchestrator inspected the replay and HUD frames: buy button at the claimed dock, two ships with ring, bold and faint routes, two-entry strip, no overlaps. Playtest notes: the buy button can cover map items at bottom centre; faint routes are very faint. Merged; tools/test.sh passes on main.

## M2b done check (2026-12-06)
- tools/test.sh on main: 871/871, ALL CHECKS PASSED, 0 orphans; layer check, determinism and the three replays (m1_basic_loop, m1_generated_map, m2b_fleet) pass.
- Capture: the fleet replay (map seed 85) shows the purchase with the buy button, then two player ships with the selection ring, bold and faint routes and a two-entry strip. Inspected by the orchestrator.
- Human gate: none; Playtest 1b moved after M2c.
