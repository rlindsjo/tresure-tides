class_name HarbourEffects
extends RefCounted
## What the harbour's buildings do to the player's next voyage (spec M5 "Effects
## on a voyage"). Builds the plain VoyageBonuses dictionary handed to voyage setup;
## the sim never reads the harbour. Levels are the finished levels (a building
## still under construction counts at its current level).

## Vision bonus in tiles by lighthouse level 0..2.
const VISION_BY_LIGHTHOUSE: Array[int] = [0, 1, 2]
## Trade fee percent and full-clean ticks by dock level 0..3 (level 0 only if the
## dock were missing; it behaves like level 1).
const TRADE_FEE_BY_DOCK: Array[int] = [100, 100, 125, 150]
const CLEAN_TICKS_BY_DOCK: Array[int] = [60, 60, 40, 20]
## Tavern perks by tavern level 0..3 (used only when the crew is fed).
const RELOAD_BY_TAVERN: Array[int] = [100, 90, 80, 70]
const SALVAGE_BY_TAVERN: Array[int] = [100, 85, 70, 55]
const CLAIM_BY_TAVERN: Array[int] = [100, 85, 70, 55]
## Fish the crew eats per voyage mode (VoyageMode order: Sprint, Standard, Long haul) [start].
const FEED_COST_BY_MODE: Array[int] = [2, 4, 6]


## The player's voyage bonuses. Tavern perks apply only when `fed` and the tavern is
## built (level 1+); otherwise its keys stay at 100.
static func bonuses(state: HarbourState, fed: bool) -> Dictionary:
	var out: Dictionary = VoyageBonuses.defaults()
	var dock: int = state.level_of(BuildingData.DOCK)
	out[VoyageBonuses.VISION_BONUS] = VISION_BY_LIGHTHOUSE[state.level_of(BuildingData.LIGHTHOUSE)]
	out[VoyageBonuses.TRADE_FEE_PERCENT] = TRADE_FEE_BY_DOCK[dock]
	out[VoyageBonuses.CLEAN_TICKS] = CLEAN_TICKS_BY_DOCK[dock]
	var shipyard: int = state.level_of(BuildingData.SHIPYARD)
	var classes: Array = [VoyageBonuses.SLOOP]
	if shipyard >= 2:
		classes.append(VoyageBonuses.BRIGANTINE)
	if shipyard >= 3:
		classes.append(VoyageBonuses.GALLEON)
	out[VoyageBonuses.BUYABLE_CLASSES] = classes
	out[VoyageBonuses.START_MAP_PIECES] = 1 if state.level_of(BuildingData.MAP_MAKER) >= 2 else 0
	var tavern: int = state.level_of(BuildingData.TAVERN) if fed else 0
	out[VoyageBonuses.RELOAD_PERCENT] = RELOAD_BY_TAVERN[tavern]
	out[VoyageBonuses.SALVAGE_PERCENT] = SALVAGE_BY_TAVERN[tavern]
	out[VoyageBonuses.CLAIM_PERCENT] = CLAIM_BY_TAVERN[tavern]
	return out


## Fish deducted at voyage start to feed the crew (0 for an unknown mode). The caller
## charges it only with a tavern (level 0: no cost, no perks); see `crew_cost`.
static func feed_cost(mode: int) -> int:
	if not VoyageMode.is_valid(mode):
		return 0
	return FEED_COST_BY_MODE[mode]


## Fish the harbour pays to feed the crew for `mode`: feed_cost with a tavern, else 0.
static func crew_cost(state: HarbourState, mode: int) -> int:
	return feed_cost(mode) if state.level_of(BuildingData.TAVERN) >= 1 else 0


## True if the harbour can feed the crew for `mode` (always true without a tavern).
static func can_feed(state: HarbourState, mode: int) -> bool:
	return state.fish >= crew_cost(state, mode)
