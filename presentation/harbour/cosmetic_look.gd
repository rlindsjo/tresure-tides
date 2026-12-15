class_name CosmeticLook
extends RefCounted
## Pure presentation helper for cosmetics: colours and names of catalog items,
## the rows of the cosmetics panel and the look a voyage gives the player's
## ship. Never changes the state; the screen calls CosmeticRules itself.

const COLORS: Dictionary = {
	"red": Color(0.85, 0.2, 0.2),
	"blue": Color(0.2, 0.4, 0.9),
	"green": Color(0.2, 0.7, 0.3),
	"black": Color(0.12, 0.12, 0.14),
	"gold": Color(0.95, 0.78, 0.2),
}
## Colour of the default flag and sail (the captain's own slot colour is used).
const DEFAULT_COLOR: Color = Color(0.95, 0.95, 0.95)

const ACT_BUY: String = "buy"
const ACT_SELECT: String = "select"
const ACT_NONE: String = "none"


## Colour of a flag or sail id such as "blue_flag"; white for the defaults.
static func color_of(item: String) -> Color:
	var key: String = item.get_slice("_", 0)
	return COLORS.get(key, DEFAULT_COLOR)


## "Blue Flag", "Default Sail", "Kraken Statue".
static func name_of(item: String) -> String:
	return item.replace("_", " ").capitalize()


## What the player's ship looks like in a voyage: {"flag": id, "sail": id}.
static func ship_look(state: HarbourState) -> Dictionary:
	return {"flag": state.flag, "sail": state.sail}


## True if the look changes the ship's sail (anything but the default sail).
static func has_custom_sail(look: Dictionary) -> bool:
	var sail: String = look.get("sail", CosmeticData.DEFAULT_SAIL)
	return sail != CosmeticData.DEFAULT_SAIL and CosmeticData.is_kind(sail, CosmeticData.SAIL)


## True if the look flies a flag of its own.
static func has_custom_flag(look: Dictionary) -> bool:
	var flag: String = look.get("flag", CosmeticData.DEFAULT_FLAG)
	return flag != CosmeticData.DEFAULT_FLAG and CosmeticData.is_kind(flag, CosmeticData.FLAG)


## Rows for the flags and sails panel (kind FLAG or SAIL), in catalog order:
## {id, name, price, text, action, enabled, color}. An owned item is selectable
## unless it is the selected one; an unowned one is bought, enabled only with
## enough gold.
static func rows(state: HarbourState, kind: String) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var selected: String = state.flag if kind == CosmeticData.FLAG else state.sail
	for id: String in CosmeticData.ITEMS.keys():
		if CosmeticData.kind_of(id) == kind:
			out.append(_row(state, id, id == selected, "Selected"))
	return out


## Rows for the statues of decoration `plot` (7 or 8): an owned statue is placed
## on that plot, an unowned one bought; the statue standing there is "Placed".
static func statue_rows(state: HarbourState, plot: int) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for id: String in CosmeticData.ITEMS.keys():
		if CosmeticData.kind_of(id) == CosmeticData.STATUE:
			out.append(_row(state, id, state.statues.get(plot, "") == id, "Placed here"))
	return out


static func _row(state: HarbourState, id: String, current: bool, current_text: String) -> Dictionary:
	var price: int = CosmeticData.price(id)
	var row: Dictionary = {"id": id, "name": name_of(id), "price": price, "color": color_of(id)}
	if current:
		row.merge({"text": current_text, "action": ACT_NONE, "enabled": false})
	elif state.owned_cosmetics.has(id):
		row.merge({"text": "Use", "action": ACT_SELECT, "enabled": true})
	else:
		row.merge({"text": "Buy (%d gold)" % price, "action": ACT_BUY, "enabled": state.gold >= price})
	return row
