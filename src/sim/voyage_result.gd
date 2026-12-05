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


## Returns null on any malformed row (missing or non-number field, or fields
## that disagree with the rules).
static func from_dict(d: Dictionary) -> VoyageResult:
	if not d.get("rows", null) is Array:
		return null
	var r := VoyageResult.new()
	for v: Variant in d["rows"]:
		if not v is Dictionary:
			return null
		var row: Dictionary = {}
		for key: String in _FIELDS:
			if not SimDict.has_num(v, key):
				return null
			row[key] = int(v[key])
		r.rows.append(row)
	var check := VoyageResult.new()
	for row: Dictionary in r.rows:
		check.rows.append(_make_row(row["captain_id"], row["gold"], row["wood"], row["fish"]))
	check._assign_places()
	if check.rows != r.rows:
		return null
	return r
