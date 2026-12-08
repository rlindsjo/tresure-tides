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

## Each row: captain_id, gold, wood, fish, value, place, bonus_percent, bonus,
## total, unbanked (all int). unbanked is what is still on the captain's ships
## (cargo slots plus the purse as one item); it is lost and not part of value.
var rows: Array[Dictionary] = []


static func from_state(state: VoyageState) -> VoyageResult:
	var r := VoyageResult.new()
	var captains: Array[Captain] = state.captains.duplicate()
	captains.sort_custom(func(a: Captain, b: Captain) -> bool: return a.id < b.id)
	for c: Captain in captains:
		var left: int = 0
		for ship: Ship in state.ships_of(c.id):
			left += ship.cargo.size() + (1 if ship.purse > 0 else 0)
		r.rows.append(_make_row(c.id, c.banked_gold, c.banked_wood, c.banked_fish, left))
	r._assign_places()
	return r


static func _make_row(captain_id: int, gold: int, wood: int, fish: int,
		unbanked: int = 0) -> Dictionary:
	return {"captain_id": captain_id, "gold": gold, "wood": wood, "fish": fish,
		"value": gold + wood + fish, "place": 0, "bonus_percent": 0, "bonus": 0,
		"total": 0, "unbanked": unbanked}


## The bonus percent for a place (50, 25, 10 for places 1 to 3, else 0).
static func percent_for_place(place: int) -> int:
	if place >= 1 and place <= BONUS_PERCENT.size():
		return BONUS_PERCENT[place - 1]
	return 0


func _assign_places() -> void:
	for row: Dictionary in rows:
		var place: int = 1
		for other: Dictionary in rows:
			if other["value"] > row["value"]:
				place += 1
		row["place"] = place
		var percent: int = percent_for_place(place)
		var bonus: int = int(row["value"]) * percent / 100  # integer division rounds down
		row["bonus_percent"] = percent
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
	"bonus_percent", "bonus", "total", "unbanked"]


## Returns null on any malformed row: a missing or non-number field, a negative
## amount, captain ids not strictly increasing, value != gold + wood + fish,
## total != value + bonus, bonus outside 0..value, or places that do not match
## the values (standard competition ranking), a bonus_percent that does not
## match the place, or a bonus that is not value * bonus_percent / 100.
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
		if row["place"] != place or row["bonus_percent"] != percent_for_place(place) \
				or row["bonus"] != int(row["value"]) * int(row["bonus_percent"]) / 100:
			return null
	return r
