class_name ShipPurchase
extends RefCounted
## Buying a ship (spec "Buying ships"). The buyer must be stopped on the dock
## of a harbour island its captain owns, carry FleetRules.SHIP_PRICE in its
## purse and belong to a fleet below FleetRules.MAX_SHIPS. Reasons are checked
## in that order and the first failing one is reported.

const EVENT_SHIP_BOUGHT: String = "ship_bought"
const REASON_NOT_AT_HARBOUR: String = "not_at_own_harbour"
const REASON_NOT_ENOUGH_GOLD: String = "not_enough_gold"
const REASON_FLEET_FULL: String = "fleet_full"

## Dock neighbours in the order a new ship is placed.
const PLACEMENT_OFFSETS: Array[Vector2i] = [
	Vector2i(0, -1), Vector2i(1, 0), Vector2i(0, 1), Vector2i(-1, 0),
	Vector2i(1, -1), Vector2i(1, 1), Vector2i(-1, 1), Vector2i(-1, -1),
]


## "" if the ship could buy now, else the reason. Unknown ship: "not_your_ship".
static func can_buy(state: VoyageState, ship_id: int) -> String:
	var ship: Ship = state.get_ship(ship_id)
	if ship == null:
		return "not_your_ship"
	if not ship.is_stopped() or not at_own_harbour(state, ship):
		return REASON_NOT_AT_HARBOUR
	if ship.purse < FleetRules.SHIP_PRICE:
		return REASON_NOT_ENOUGH_GOLD
	if state.ships_of(ship.captain_id).size() >= FleetRules.MAX_SHIPS:
		return REASON_FLEET_FULL
	return ""


## The ship stands on the dock of a harbour island its captain owns.
static func at_own_harbour(state: VoyageState, ship: Ship) -> bool:
	for claim: IslandClaim in state.claims:
		if claim.owner != ship.captain_id:
			continue
		var island: IslandSite = state.map.get_island(claim.island_id)
		if island != null and island.harbour and island.dock == ship.cell():
			return true
	return false


## Buys a ship for `buyer`. Returns "" on success, else the reason (nothing changes).
static func buy(state: VoyageState, buyer: Ship, events: Array[GameEvent]) -> String:
	var reason: String = can_buy(state, buyer.id)
	if reason != "":
		return reason
	var dock: Vector2i = buyer.cell()
	var island_id: int = _island_at(state, buyer)
	buyer.purse -= FleetRules.SHIP_PRICE
	var cell: Vector2i = _free_cell_near(state, dock)
	var ship := Ship.new()
	ship.id = state.ids.allocate()
	ship.captain_id = buyer.captain_id
	ship.ship_class = FleetRules.BUYABLE_CLASS
	ship.heading = buyer.heading
	ship.position = Vector2(cell) + Vector2(0.5, 0.5)
	state.ships.append(ship)  # the new id is the largest, so the order holds
	events.append(GameEvent.make(EVENT_SHIP_BOUGHT, state.tick,
		{"captain_id": ship.captain_id, "ship_id": ship.id, "buyer_ship_id": buyer.id,
			"island_id": island_id, "price": FleetRules.SHIP_PRICE, "cell": [cell.x, cell.y]}))
	return ""


static func _island_at(state: VoyageState, ship: Ship) -> int:
	for claim: IslandClaim in state.claims:
		var island: IslandSite = state.map.get_island(claim.island_id)
		if claim.owner == ship.captain_id and island != null and island.dock == ship.cell():
			return island.id
	return -1


## First sailable neighbour of the dock that no ship occupies, else the dock.
static func _free_cell_near(state: VoyageState, dock: Vector2i) -> Vector2i:
	for offset: Vector2i in PLACEMENT_OFFSETS:
		var cell: Vector2i = dock + offset
		if Passability.is_open(state.map, cell) and not _occupied(state, cell):
			return cell
	return dock


static func _occupied(state: VoyageState, cell: Vector2i) -> bool:
	for ship: Ship in state.ships:
		if ship.cell() == cell:
			return true
	return false
