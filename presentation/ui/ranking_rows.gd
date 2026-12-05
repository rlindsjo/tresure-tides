class_name RankingRows
extends RefCounted
## Live ranking: one row per captain, from banked values.


## Rows {captain_id, slot, color, value, place}, sorted by place then slot.
## Places come from VoyageResult (ties share the better place).
static func rows(state: VoyageState) -> Array[Dictionary]:
	var result: VoyageResult = VoyageResult.from_state(state)
	var out: Array[Dictionary] = []
	for row: Dictionary in result.rows:
		var captain: Captain = state.get_captain(row["captain_id"])
		if captain == null:
			continue
		out.append({"captain_id": captain.id, "slot": captain.slot,
			"color": ViewConstants.slot_color(captain.slot),
			"value": row["value"], "place": row["place"]})
	out.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		if a["place"] != b["place"]:
			return a["place"] < b["place"]
		return a["slot"] < b["slot"])
	return out
