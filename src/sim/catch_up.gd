class_name CatchUp
extends RefCounted
## Live ranking by banked value for the catch-up rules (spec M4 T3). Banked value
## only (gold + wood + fish, like VoyageResult), never cargo on board.
##
## leaders: the captains at the top, only if the top value is above 0 and strictly
## above at least one other captain. trailing: the captains tied for the lowest
## value, only if the gap from the top is at least CATCHUP_MIN_GAP. Both sorted by
## captain id and public (banked values are on the HUD already).

const EVENT_CATCHUP_CHANGED: String = "catchup_changed"


static func update(state: VoyageState, events: Array[GameEvent]) -> void:
	var lists: Dictionary = compute(state)
	var new_leaders: Array[int] = lists["leaders"]
	var new_trailing: Array[int] = lists["trailing"]
	if new_leaders == state.leaders and new_trailing == state.trailing:
		return
	state.leaders = new_leaders
	state.trailing = new_trailing
	events.append(GameEvent.make(EVENT_CATCHUP_CHANGED, state.tick,
		{"leaders": new_leaders.duplicate(), "trailing": new_trailing.duplicate()}))


## {"leaders": Array[int], "trailing": Array[int]} for the current banked values.
static func compute(state: VoyageState) -> Dictionary:
	var leaders: Array[int] = []
	var trailing: Array[int] = []
	if state.captains.is_empty():
		return {"leaders": leaders, "trailing": trailing}
	var highest: int = -1
	var lowest: int = -1
	for c: Captain in state.captains:
		var value: int = value_of(c)
		highest = value if highest < 0 else maxi(highest, value)
		lowest = value if lowest < 0 else mini(lowest, value)
	if highest > 0 and highest > lowest:
		for c: Captain in state.captains:  # sorted by id
			if value_of(c) == highest:
				leaders.append(c.id)
	if highest > lowest and highest - lowest >= SimConstants.CATCHUP_MIN_GAP:
		for c: Captain in state.captains:
			if value_of(c) == lowest:
				trailing.append(c.id)
	return {"leaders": leaders, "trailing": trailing}


static func value_of(captain: Captain) -> int:
	return captain.banked_gold + captain.banked_wood + captain.banked_fish
