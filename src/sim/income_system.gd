class_name IncomeSystem
extends RefCounted
## Owned islands pay their owner 1 gold every PERIOD_TICKS, straight into
## banked gold. The clock starts when the island is claimed (ClaimSystem sets
## next_income_tick) and restarts on takeover.

const EVENT_ISLAND_INCOME: String = "island_income"
const PERIOD_TICKS: int = 20 * SimConstants.TICKS_PER_SECOND
const GOLD_PER_PERIOD: int = 1


static func run(state: VoyageState, events: Array[GameEvent]) -> void:
	for claim: IslandClaim in state.claims:
		if claim.owner < 0 or claim.next_income_tick > state.tick:
			continue
		var captain: Captain = state.get_captain(claim.owner)
		if captain != null:
			captain.banked_gold += GOLD_PER_PERIOD
			events.append(GameEvent.make(EVENT_ISLAND_INCOME, state.tick,
				{"captain_id": captain.id, "island_id": claim.island_id,
					"gold": GOLD_PER_PERIOD}))
		claim.next_income_tick += PERIOD_TICKS
