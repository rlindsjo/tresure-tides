class_name PaintSystem
extends RefCounted
## Per-tick paint upkeep (spec M3 T2), run after banking.
##
## Per ship: a drenched ship only counts its drench down (event ship_recovered
## at 0) and neither scrubs nor cleans. Otherwise a painted ship stopped on its
## own home dock is cleaned (CLEAN_POINTS every CLEAN_TICKS; clean_ticks resets
## when it leaves), and any other painted ship scrubs at sea (SCRUB_POINTS every
## SCRUB_TICKS). Coverage reached so far stays when cleaning is interrupted.

const EVENT_SHIP_RECOVERED: String = "ship_recovered"


static func run(state: VoyageState, events: Array[GameEvent]) -> void:
	for ship: Ship in state.ships:
		if ship.drenched_ticks > 0:
			ship.drenched_ticks -= 1
			if ship.drenched_ticks == 0:
				events.append(GameEvent.make(EVENT_SHIP_RECOVERED, state.tick,
					{"captain_id": ship.captain_id, "ship_id": ship.id}))
			continue
		if ship.paint_coverage <= 0:
			ship.scrub_ticks = 0
			ship.clean_ticks = 0
		elif DockWork.at_home_dock(state, ship):
			_clean(ship)
		else:
			ship.clean_ticks = 0
			_scrub(ship)


static func _clean(ship: Ship) -> void:
	ship.clean_ticks += 1
	if ship.clean_ticks >= SimConstants.CLEAN_TICKS:
		ship.clean_ticks = 0
		PaintRules.remove_coverage(ship, SimConstants.CLEAN_POINTS)


static func _scrub(ship: Ship) -> void:
	ship.scrub_ticks += 1
	if ship.scrub_ticks >= SimConstants.SCRUB_TICKS:
		ship.scrub_ticks = 0
		PaintRules.remove_coverage(ship, SimConstants.SCRUB_POINTS)
