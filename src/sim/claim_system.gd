class_name ClaimSystem
extends RefCounted
## Raising the flag on a harbour island (spec "Claiming").
##
## A ship with a CLAIM order that is stopped on the island's dock tile works
## for CLAIM_TICKS (60 ticks: the 60th tick stopped there completes it). Then
## the owner becomes that captain, the order is cleared and the island's
## income clock starts. Rivals take claimed islands the same way. A ship that
## already owns the island just has its order cleared on arrival (no wait).
## A ship busy banking is left alone until that action ends. Claiming goes
## before salvage and digging (DockWork). When the owner changes, other ships'
## progress on that island is reset.

const EVENT_ISLAND_CLAIMED: String = "island_claimed"
const CLAIM_TICKS: int = 3 * SimConstants.TICKS_PER_SECOND
const OWN_ACTIONS: Array[int] = [Ship.ActionKind.CLAIM]


static func run(state: VoyageState, events: Array[GameEvent]) -> void:
	for ship: Ship in state.ships:
		if not ship.can_act(OWN_ACTIONS):
			continue
		if not DockWork.can_claim(state, ship):
			ship.clear_action()
			continue
		var claim: IslandClaim = state.get_claim(ship.order_island_id)
		if claim.owner == ship.captain_id:
			ship.clear_order()
			ship.clear_action()
		elif _advance(state, ship, claim.island_id):
			var previous: int = claim.owner
			claim.owner = ship.captain_id
			state.port_safety[Ports.island_key(claim.island_id)] = SimConstants.PORT_SAFETY_START
			state.port_last_raid_tick.erase(Ports.island_key(claim.island_id))
			claim.next_income_tick = state.tick + IncomeSystem.PERIOD_TICKS
			ship.clear_order()
			ship.clear_action()
			_reset_rivals(state, ship, claim.island_id)
			events.append(GameEvent.make(EVENT_ISLAND_CLAIMED, state.tick,
				{"captain_id": ship.captain_id, "ship_id": ship.id, "island_id": claim.island_id,
					"previous_owner": previous}))


## One tick of claim work; true when it completes the claim.
static func _advance(state: VoyageState, ship: Ship, island_id: int) -> bool:
	var total: int = claim_ticks(state, ship.captain_id)
	return ship.advance_action(Ship.ActionKind.CLAIM, island_id, total) >= total


## Claim work for a captain: CLAIM_TICKS, scaled by the player's claim_percent.
static func claim_ticks(state: VoyageState, captain_id: int) -> int:
	return VoyageBonuses.scale(CLAIM_TICKS,
		VoyageBonuses.value(state, captain_id, VoyageBonuses.CLAIM_PERCENT))


## The owner just changed: other ships working on this island start over, so a
## rival finishing on the same tick does not instantly take it back.
static func _reset_rivals(state: VoyageState, winner: Ship, island_id: int) -> void:
	for other: Ship in state.ships:
		if other != winner and other.action_kind == Ship.ActionKind.CLAIM \
				and other.action_target_id == island_id:
			other.clear_action()
