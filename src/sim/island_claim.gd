class_name IslandClaim
extends RefCounted
## Ownership of one harbour island. `owner` is a captain id or -1;
## `next_income_tick` is -1 while unowned.

var island_id: int = 0
var owner: int = -1
var next_income_tick: int = -1


func to_dict() -> Dictionary:
	return {"island_id": island_id, "owner": owner, "next_income_tick": next_income_tick}


## Returns null on any malformed field.
static func from_dict(d: Dictionary) -> IslandClaim:
	for key: String in ["island_id", "owner", "next_income_tick"]:
		if not SimDict.has_num(d, key):
			return null
	var c := IslandClaim.new()
	c.island_id = int(d["island_id"])
	c.owner = int(d["owner"])
	c.next_income_tick = int(d["next_income_tick"])
	return c
