class_name VoyageResult
extends RefCounted
## Final standings of a voyage, one row per captain in captain id order.
##
## value = banked gold + wood + fish (each worth 1). Place uses standard
## competition ranking: 1 + the number of captains with strictly more value, so
## values 10, 10, 5 give places 1, 1, 3. Tied captains share the better place
## and its bonus. Bonus is 50% / 25% / 10% of the captain's own value for
## place 1 / 2 / 3 (rounded down), 0 otherwise. Cargo and purse still on board
## are ignored. total = value + bonus.

## Percent of own value awarded for place 1, 2 and 3.
const BONUS_PERCENT: Array[int] = [50, 25, 10]

## Each row: captain_id, gold, wood, fish, value, place, bonus, total (all int).
var rows: Array[Dictionary] = []


static func from_state(state: VoyageState) -> VoyageResult:
	var r := VoyageResult.new()
	var captains: Array[Captain] = state.captains.duplicate()
	captains.sort_custom(func(a: Captain, b: Captain) -> bool: return a.id < b.id)
	for c: Captain in captains:
		r.rows.append(_make_row(c.id, c.banked_gold, c.banked_wood, c.banked_fish))
	r._assign_places()
	return r


static func _make_row(captain_id: int, gold: int, wood: int, fish: int) -> Dictionary:
	return {"captain_id": captain_id, "gold": gold, "wood": wood, "fish": fish,
		"value": gold + wood + fish, "place": 0, "bonus": 0, "total": 0}


func _assign_places() -> void:
	for row: Dictionary in rows:
		var place: int = 1
		for other: Dictionary in rows:
			if other["value"] > row["value"]:
				place += 1
		row["place"] = place
		var bonus: int = 0
		if place <= BONUS_PERCENT.size():
			bonus = int(row["value"]) * BONUS_PERCENT[place - 1] / 100  # integer division rounds down
		row["bonus"] = bonus
		row["total"] = int(row["value"]) + bonus


## The row for a captain id, or an empty dictionary.
func row_for(captain_id: int) -> Dictionary:
	for row: Dictionary in rows:
		if row["captain_id"] == captain_id:
			return row
	return {}


func to_dict() -> Dictionary:
	var out: Array = []
	for row: Dictionary in rows:
		out.append(row.duplicate())
	return {"rows": out}


const _FIELDS: Array[String] = ["captain_id", "gold", "wood", "fish", "value", "place",
	"bonus", "total"]


## Returns null on any malformed row: a missing or non-number field, a negative
## amount, captain ids not strictly increasing, value != gold + wood + fish,
## total != value + bonus, bonus outside 0..value, or places that do not match
## the values (standard competition ranking). The bonus percentages are not
## re-derived, so changing them does not invalidate old files.
static func from_dict(d: Dictionary) -> VoyageResult:
	if not d.get("rows", null) is Array:
		return null
	var r := VoyageResult.new()
	for v: Variant in d["rows"]:
		if not v is Dictionary:
			return null
		var row: Dictionary = {}
		for key: String in _FIELDS:
			if not SimDict.has_num(v, key) or int(v[key]) < 0:
				return null
			row[key] = int(v[key])
		if not r.rows.is_empty() and row["captain_id"] <= r.rows[-1]["captain_id"]:
			return null
		if row["value"] != row["gold"] + row["wood"] + row["fish"] \
				or row["total"] != row["value"] + row["bonus"] or row["bonus"] > row["value"]:
			return null
		r.rows.append(row)
	for row: Dictionary in r.rows:
		var place: int = 1
		for other: Dictionary in r.rows:
			if other["value"] > row["value"]:
				place += 1
		if row["place"] != place:
			return null
	return r
