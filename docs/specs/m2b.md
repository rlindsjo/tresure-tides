# M2b Fleet: technical spec

Written by the orchestrator from `docs/design.md` ("Fleet") and the owner's
answers of 2026-12-06 (see `decisions.md`). Implementers build to this;
reviewers check against it and `design.md`. If they disagree, ask.

Delivers: several ships per captain in the simulation, buying ships at claimed
harbour islands, ship selection and the ship strip.
Done when: unit, determinism and replay tests pass (`tools/test.sh`), and a
replayed voyage captures frames of the player buying and ordering a second
ship. Human gate: none; Playtest 1b moved after M2c Shore loot (owner, 2026-12-06).

## Ground rules

- All M1/M2 rules still hold (CLAUDE.md, `docs/specs/m1.md`, `docs/specs/m2.md`).
- Rivals still sit at home (no AI until M3), so in play only the player buys.
  The simulation must support every captain buying (tests do it).
- **No behaviour change for one-ship voyages** apart from ids in state, events
  and commands: the two M1 replays must give the same per-captain results
  after re-recording (only the hash may change). The re-record reason says so.

## T1 Ship ids and per-ship orders (src/core, src/sim, tests; replays)

**Ship ids.** `Ship.id: int`. `Voyage.create` allocates captain ids first (as
now, 1..N in slot order), then one starting ship per captain in slot order
(ids N+1..2N). Bought ships (T2) allocate from the same `state.ids`.
`state.ships` is sorted by ship id. Systems iterate `state.ships` in that
order, so every "lower captain id wins" rule becomes "lower ship id wins";
update the doc comments that say "captain id order".

**State helpers** (`VoyageState`):
- `get_ship(ship_id) -> Ship` (by ship id; replaces the by-captain lookup),
- `ships_of(captain_id) -> Array[Ship]` (sorted by id),
- `first_ship_of(captain_id) -> Ship` (lowest id, or null) for callers that
  genuinely want "the captain's ship" in one-ship code paths; prefer
  `ships_of`.
- `to_dict`/`from_dict`: ships carry `"id"`. `from_dict` rejects ship ids not
  strictly increasing, a ship whose captain is unknown, a captain with no ship
  or more than `FleetRules.MAX_SHIPS` ships, and any captain or ship id
  `>= ids.next_id`. Remove the "one ship per captain, same order" check.

**`FleetRules`** (`src/sim/fleet_rules.gd`, constants only for now):
`MAX_SHIPS := 3`, `SHIP_PRICE := 10`, `BUYABLE_CLASS := ShipClass.Kind.SLOOP`.

**Commands.** New base `ShipCommand extends Command` (`src/core/ship_command.gd`)
with `ship_id: int`, written and read as `"ship_id"` (required; missing or
non-number → `from_dict` returns null). `SailToCommand`, `ClaimCommand` and
`CancelCommand` extend it. `CommandSystem._apply` looks up
`state.get_ship(cmd.ship_id)` and rejects with reason `"not_your_ship"` if it
is null or belongs to another captain. All `order_rejected` events gain
`"ship_id"`.

**Events.** Every ship-scoped event gains `"ship_id"` (keep `"captain_id"`):
`ship_arrived`, `crate_collected`, `wreck_salvaged`, `treasure_dug`,
`island_claimed`, `item_banked`, `banking_done`, `order_rejected`.

**Fog and visibility.** `FogSystem.run` already reveals per ship; keep it.
`Visibility.can_see(state, viewer_id, pos)` is true if any of the viewer's
ships sees `pos`. `visible_ships` returns all the viewer's own ships plus
rivals any of them sees, sorted by ship id.

**OrderPicker.** `pick(state, captain_id, ship_id, cell)`: same rules, the
command carries `ship_id`. Null if the ship is not the captain's.

**Replays.** `Replay.FORMAT_VERSION = 2`; version 1 files are refused with a
clear error (no migration). Update `tests/fixtures/scripted_voyage.gd` and
`tools/record_replay.gd` so commands carry the captain's starting ship id
(captain id + captain count). Re-record both M1 replays with a reason, and
confirm in the report that per-captain results are unchanged. Update
`tests/replays/README.md`.

**Presentation compile fixes only.** Every `get_ship(captain_id)` caller in
`presentation/`, `tools/` and tests moves to `first_ship_of(captain_id)` (or
the ship id where the code has it) so the game still runs with one ship. Real
fleet presentation is T3/T4.

**Tests** (new or updated, in `tests/unit/core` and `tests/unit/sim`): ship ids
allocated after captains; ships sorted by id; `get_ship`/`ships_of`;
round-trip of a state with 2 ships for one captain; `from_dict` rejections
above; `ShipCommand` round-trip and missing `ship_id`; orders to a rival's
ship and to an unknown ship are rejected with `not_your_ship`; two ships of
one captain move independently on separate orders; a cancel affects only its
ship; fog revealed by a second ship; `can_see` via the second ship; contested
crate goes to the lower ship id; both ships of one captain bank at home and
both credit the captain; events carry `ship_id`; determinism test with two
ships per captain (constructed in a test helper by adding a ship to the
state, since buying is T2).

## T2 Buying ships (src/sim, src/core, tests)

`BuyShipCommand extends ShipCommand`, type `"buy_ship"`, no extra fields (the
class is always `FleetRules.BUYABLE_CLASS` for now).

`ShipPurchase` (`src/sim/ship_purchase.gd`), called by `CommandSystem` when
it applies the command. The buying ship must:
1. be stopped (`is_stopped()`),
2. be on the dock tile of a harbour island whose claim owner is its captain
   (else reject `"not_at_own_harbour"`; this also covers the home dock),
3. have `purse >= FleetRules.SHIP_PRICE` (else `"not_enough_gold"`),
4. belong to a captain with fewer than `MAX_SHIPS` ships (else `"fleet_full"`).
Check in that order; the first failing reason is reported.

On success: `purse -= SHIP_PRICE`; a new `Ship` with a fresh id, class
`BUYABLE_CLASS`, the buyer's heading, empty cargo and purse, no path, order or
action, placed at the centre of the first sailable cell among the dock's
neighbours in the order N, E, S, W, NE, SE, SW, NW whose cell no ship
currently occupies (`ship.cell()`); if none is free, on the dock. Append and
keep `state.ships` sorted by id. Event `ship_bought`:
`{captain_id, ship_id (the new one), buyer_ship_id, island_id, price, cell}`.
The buyer's own order, action and position are untouched. The new ship
reveals fog that same tick (FogSystem runs after commands).

Also add `ShipPurchase.can_buy(state, ship_id) -> String` returning `""` or
the reason, so presentation can grey the button without duplicating rules,
plus `ShipPurchase.at_own_harbour(state, ship) -> bool` (condition 2 alone)
so presentation knows when to show the button at all.

**Tests:** each rejection reason (moving ship, home dock, rival's island,
unclaimed island, 9 gold, fleet of 3) and the first-failing order; exact 10
gold leaves 0; placement order N first, skipping land and occupied cells,
fallback to the dock; new ship id > all ids; event fields; the new ship can
be ordered next tick and its cargo/purse are separate; the buyer's salvage
action and any claim order for another island continue (a claim action on
this island cannot exist: buying needs ownership); serialisation and replay round-trip of a voyage
with a purchase; determinism with purchases by two captains on the same
tick (lower captain first, by command order).

## T3 Selection, orders and ship views (presentation, tests)

- `ShipSelection` (`presentation/voyage/ship_selection.gd`, RefCounted, GUT
  tested): `selected_id`; starts on the player's first ship; `select(state,
  ship_id) -> bool` accepts only the player's own ships; `validate(state)`
  falls back to the lowest own ship id if the selection is gone. A
  `changed` signal for views.
- `VoyageRunner` owns the selection; `smoothed_position`/`smoothed_heading`
  and `_previous` are keyed by **ship id**; ships appearing mid-voyage start
  smoothing at their spawn position (no slide in from 0,0).
- Input: a tap within `SELECT_RADIUS_PX = 40` screen px of one of the
  player's ships (smoothed, drawn position) selects it (nearest wins) and
  sends no order. Otherwise the tap orders the selected ship
  (`OrderPicker.pick(..., selected_id, cell)`). Long-press cancels the
  selected ship's order. Pure hit-test logic goes in a testable RefCounted.
- `VoyageView` keeps one `ShipView` per ship (keyed by ship id) and adds
  views when `ship_bought` events arrive. The selected ship gets a ring
  (captain colour, light outline, under the sprite). Own ships always drawn;
  rivals by `Visibility.can_see`.
- Route line: the selected ship's route bold; other own ships' routes thin
  and faint so the player sees what every ship is doing.
- Camera follows the selected ship. Selecting by tap keeps the current
  follow state; Recentre centres on the selected ship.
- Toasts: player-ship events still toast; add "New sloop!" on the player's
  `ship_bought` and readable texts for `not_enough_gold`, `fleet_full`,
  `not_at_own_harbour`.

## T4 Ship strip, buy button, HUD (presentation, tests)

- **Ship strip:** a vertical panel on the left edge below the ranking, one
  button per player ship (at least 64 x 64 px): ship icon in the captain's
  colour, number 1-3 in id order, a small cargo fill (`3/3`) and purse. The
  selected one is highlighted. Pressing selects it and recentres the camera
  on it. With one ship the strip still shows (so players learn it exists).
- **Buy button:** "Buy sloop (10 gold)", bottom centre above or beside
  Recentre (no overlap at 1280 x 720), shown only while
  `ShipPurchase.at_own_harbour` holds for the selected ship; disabled with
  the reason as a short caption when `can_buy` is not `""`. Pressing submits
  `BuyShipCommand` for the selected ship. Text and price come from
  `FleetRules`.
- **Status panel** shows the selected ship's cargo and purse ("Gold on
  board" stays); banked totals unchanged.
- **Minimap** draws all the player's ships, the selected one larger or
  outlined; rivals as now (visible only).
- Pure parts (strip rows, button state from `can_buy`) are RefCounted with
  GUT tests; HUD preview capture updated to show 2 ships and the buy button.

## T5 Fleet replay, capture and done check

- `tests/replays/m2b_fleet.json`: a generated map (pick a seed with a
  harbour island and enough gold reachable early); the player salvages or
  digs to 10+ gold, claims the island, buys a sloop, then orders both ships
  to different places, and banks with the new one. Rivals idle. Recorded via
  `tools/record_replay.gd` (add a `--fleet` option or a scripted entry; keep
  the tool's reason rule). `test_replays.gd` runs it like the others and
  additionally asserts a `ship_bought` event and that the bought ship banked.
- `replay_capture.tscn` plays it; `tools/capture.sh` frames around the
  purchase and after the second order show: the buy button, two player ships
  with the selection ring, two routes, the strip with two entries.
- Orchestrator inspects the frames (shapes, overlaps, outlines) and runs
  `tools/test.sh` on main.

## Order and parallelism

T1 → T2 → T3 → T4 → T5, each merged to `main` after review before the next
starts (each builds on the previous one's classes).
