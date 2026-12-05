class_name ClaimSystem
extends RefCounted
## Raising the flag on a harbour island (spec "Claiming").
##
## A ship with a CLAIM order that is stopped on the island's dock tile works
## for CLAIM_TICKS (60 ticks: the 60th tick stopped there completes it). Then
## the owner becomes that captain, the order is cleared and the island's
## income clock starts. Rivals take claimed islands the same way. A ship that
## already owns the island just has its order cleared on arrival (no wait).
## A ship busy salvaging or banking is left alone until that action ends.

const EVENT_ISLAND_CLAIMED: String = "island_claimed"
const CLAIM_TICKS: int = 3 * SimConstants.TICKS_PER_SECOND
const OWN_ACTIONS: Array[int] = [Ship.ActionKind.CLAIM]


static func run(state: VoyageState, events: Array[GameEvent]) -> void:
	for ship: Ship in state.ships:
		if not ship.can_act(OWN_ACTIONS):
			continue
		var claim: IslandClaim = null
		if ship.order_kind == Ship.OrderKind.CLAIM and ship.is_stopped():
			claim = state.get_claim(ship.order_island_id)
		if claim == null or ship.cell() != _dock(state, claim.island_id):
			ship.clear_action()
			continue
		if claim.owner == ship.captain_id:
			ship.clear_order()
			ship.clear_action()
		elif ship.advance_action(Ship.ActionKind.CLAIM, claim.island_id) >= CLAIM_TICKS:
			var previous: int = claim.owner
			claim.owner = ship.captain_id
			claim.next_income_tick = state.tick + IncomeSystem.PERIOD_TICKS
			ship.clear_order()
			ship.clear_action()
			events.append(GameEvent.make(EVENT_ISLAND_CLAIMED, state.tick,
				{"captain_id": ship.captain_id, "island_id": claim.island_id,
					"previous_owner": previous}))


static func _dock(state: VoyageState, island_id: int) -> Vector2i:
	for island: IslandSite in state.map.islands:
		if island.id == island_id:
			return island.dock
	return Vector2i(-1, -1)
