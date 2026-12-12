class_name CosmeticRules
extends RefCounted
## Applies cosmetic commands (docs/specs/m5.md "Cosmetics"). Each runs
## advance(now) first and returns HarbourRules.OK or an error code; a rejected
## command changes nothing else. Errors are checked in the order listed per
## function.

const UNKNOWN_ITEM: String = "unknown_item"
const ALREADY_OWNED: String = "already_owned"
const NOT_OWNED: String = "not_owned"
## The item exists but is of another kind (a sail for SetFlag, a flag for PlaceStatue).
const WRONG_KIND: String = "wrong_kind"
const PLOT_NOT_DECOR: String = "plot_not_decor"


## unknown_item, already_owned, not_enough_resources (gold). Deducts the price.
static func buy(state: HarbourState, cmd: BuyCosmeticCommand) -> String:
	state.advance(cmd.now)
	if not CosmeticData.exists(cmd.item):
		return UNKNOWN_ITEM
	if state.owned_cosmetics.has(cmd.item):
		return ALREADY_OWNED
	var price: int = CosmeticData.price(cmd.item)
	if state.gold < price:
		return HarbourRules.NOT_ENOUGH_RESOURCES
	state.gold -= price
	state.owned_cosmetics.append(cmd.item)
	return HarbourRules.OK


## unknown_item, wrong_kind, not_owned.
static func set_flag(state: HarbourState, cmd: SetFlagCommand) -> String:
	state.advance(cmd.now)
	var err: String = _owned_of_kind(state, cmd.item, CosmeticData.FLAG)
	if err == HarbourRules.OK:
		state.flag = cmd.item
	return err


## unknown_item, wrong_kind, not_owned.
static func set_sail(state: HarbourState, cmd: SetSailCommand) -> String:
	state.advance(cmd.now)
	var err: String = _owned_of_kind(state, cmd.item, CosmeticData.SAIL)
	if err == HarbourRules.OK:
		state.sail = cmd.item
	return err


## unknown_item, wrong_kind, not_owned, plot_not_decor (any plot but 7 and 8),
## plot_occupied (another statue there). A statue stands on at most one plot:
## placing one already standing elsewhere moves it; on its own plot it is a no-op.
static func place_statue(state: HarbourState, cmd: PlaceStatueCommand) -> String:
	state.advance(cmd.now)
	var err: String = _owned_of_kind(state, cmd.item, CosmeticData.STATUE)
	if err != HarbourRules.OK:
		return err
	if not BuildingData.is_decor_plot(cmd.plot):
		return PLOT_NOT_DECOR
	var there: String = state.statues.get(cmd.plot, "")
	if there != "" and there != cmd.item:
		return HarbourRules.PLOT_OCCUPIED
	for p: int in state.statues.keys():
		if state.statues[p] == cmd.item:
			state.statues.erase(p)
	state.statues[cmd.plot] = cmd.item
	return HarbourRules.OK


static func _owned_of_kind(state: HarbourState, item: String, kind: String) -> String:
	if not CosmeticData.exists(item):
		return UNKNOWN_ITEM
	if not CosmeticData.is_kind(item, kind):
		return WRONG_KIND
	if not state.owned_cosmetics.has(item):
		return NOT_OWNED
	return HarbourRules.OK
