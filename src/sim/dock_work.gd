class_name DockWork
extends RefCounted
## Which dock work a ship has to do right now. Dock work goes first (owner's
## decision): a stopped ship that can bank or raise its claimed flag does that
## before any salvage or digging, and salvage in progress yields to it.
## SalvageSystem asks `pending`; BankingSystem and ClaimSystem use the same
## predicates for their own conditions, so the rule lives in one place.


## True if the ship has banking or claiming to do this tick.
static func pending(state: VoyageState, ship: Ship) -> bool:
	return can_bank(state, ship) or can_claim(state, ship)


## Stopped on its own captain's home dock and carrying something.
static func can_bank(state: VoyageState, ship: Ship) -> bool:
	return at_home_dock(state, ship) and (not ship.cargo.is_empty() or ship.purse > 0)


## Stopped on its own captain's home dock tile (carrying anything or not).
static func at_home_dock(state: VoyageState, ship: Ship) -> bool:
	var captain: Captain = state.get_captain(ship.captain_id)
	return captain != null and ship.is_stopped() and ship.cell() == captain.home_dock


## CLAIM order, stopped on that island's dock tile.
static func can_claim(state: VoyageState, ship: Ship) -> bool:
	if ship.order_kind != Ship.OrderKind.CLAIM or not ship.is_stopped():
		return false
	var island: IslandSite = state.map.get_island(ship.order_island_id)
	return island != null and state.get_claim(island.id) != null and ship.cell() == island.dock
