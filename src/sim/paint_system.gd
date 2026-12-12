class_name PaintSystem
extends RefCounted
## Per-tick paint upkeep (spec M3 T2), run after banking.
##
## countdown runs first in the paint step, before the cannons, so a drench set
## by a ball stands still for exactly DRENCH_TICKS ticks: drenched ships count
## down and emit ship_recovered at 0. upkeep runs after the cannons: a drenched
## ship neither scrubs nor cleans; otherwise a painted ship stopped on its
## own home dock is cleaned (CLEAN_POINTS every CLEAN_TICKS; clean_ticks resets
## when it leaves), and any other painted ship scrubs at sea (SCRUB_POINTS every
## SCRUB_TICKS). Coverage reached so far stays when cleaning is interrupted.
## run does both in that order (for callers outside the tick loop).

const EVENT_SHIP_RECOVERED: String = "ship_recovered"


static func run(state: VoyageState, events: Array[GameEvent]) -> void:
	countdown(state, events)
	upkeep(state)


static func countdown(state: VoyageState, events: Array[GameEvent]) -> void:
	for ship: Ship in state.ships:
		if ship.drenched_ticks > 0:
			ship.drenched_ticks -= 1
			if ship.drenched_ticks == 0:
				events.append(GameEvent.make(EVENT_SHIP_RECOVERED, state.tick,
					{"captain_id": ship.captain_id, "ship_id": ship.id}))


static func upkeep(state: VoyageState) -> void:
	for ship: Ship in state.ships:
		if ship.drenched_ticks > 0:
			continue
		if ship.paint_coverage <= 0:
			ship.scrub_ticks = 0
			ship.clean_ticks = 0
		elif DockWork.at_home_dock(state, ship):
			_clean(ship, VoyageBonuses.clean_step_ticks(state, ship.captain_id))
		else:
			ship.clean_ticks = 0
			_scrub(ship)


## `step_ticks` is CLEAN_TICKS, or shorter for the player with a better dock.
static func _clean(ship: Ship, step_ticks: int) -> void:
	ship.clean_ticks += 1
	if ship.clean_ticks >= step_ticks:
		ship.clean_ticks = 0
		PaintRules.remove_coverage(ship, SimConstants.CLEAN_POINTS)


static func _scrub(ship: Ship) -> void:
	ship.scrub_ticks += 1
	if ship.scrub_ticks >= SimConstants.SCRUB_TICKS:
		ship.scrub_ticks = 0
		PaintRules.remove_coverage(ship, SimConstants.SCRUB_POINTS)
