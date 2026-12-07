class_name PaintRules
extends RefCounted
## Pure paint rules (spec M3 T2): hits, drenching and the speed penalty.

const EVENT_SHIP_DRENCHED: String = "ship_drenched"


## Slowdown from coverage: 1.0 - 0.1 per whole PAINT_SPEED_STEP (24 -> 1.0, 25 -> 0.9, 75 -> 0.7).
static func speed_factor(coverage: int) -> float:
	return 1.0 - 0.1 * float(coverage / SimConstants.PAINT_SPEED_STEP)


## One paint ball hits `ship`. Ignored while the ship is drenched. Otherwise the
## ship loses its last cargo item (if any), gains PAINT_PER_HIT coverage (capped
## at PAINT_MAX, one layer per 5 points), and on reaching PAINT_MAX it drenches:
## it stops, drops half of the remaining cargo (rounded down, from the end of
## the slot list) and falls back to DRENCH_COVERAGE_AFTER (oldest layers go).
## Returns the cargo items lost, in drop order; the caller spawns them as crates.
## The purse is never dropped.
static func apply_hit(ship: Ship, shooter_captain_id: int, events: Array[GameEvent],
		tick: int) -> Array[String]:
	var dropped: Array[String] = []
	if ship.drenched_ticks > 0:
		return dropped
	if not ship.cargo.is_empty():
		dropped.append(ship.cargo.pop_back())
	var added: int = mini(SimConstants.PAINT_PER_HIT, SimConstants.PAINT_MAX - ship.paint_coverage)
	for i: int in added / 5:
		ship.paint_layers.append(shooter_captain_id)
	ship.paint_coverage += added
	if ship.paint_coverage < SimConstants.PAINT_MAX:
		return dropped
	for i: int in ship.cargo.size() / 2:
		dropped.append(ship.cargo.pop_back())
	ship.clear_order()
	ship.clear_action()
	ship.drenched_ticks = SimConstants.DRENCH_TICKS
	ship.scrub_ticks = 0
	ship.clean_ticks = 0
	remove_coverage(ship, ship.paint_coverage - SimConstants.DRENCH_COVERAGE_AFTER)
	events.append(GameEvent.make(EVENT_SHIP_DRENCHED, tick,
		{"captain_id": ship.captain_id, "ship_id": ship.id,
			"shooter_captain_id": shooter_captain_id}))
	return dropped


## Removes up to `points` of coverage, oldest layers first.
static func remove_coverage(ship: Ship, points: int) -> void:
	var removed: int = mini(points, ship.paint_coverage)
	for i: int in removed / 5:
		ship.paint_layers.pop_front()
	ship.paint_coverage -= removed
