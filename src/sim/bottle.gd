class_name Bottle
extends RefCounted
## A message in a bottle floating on a sea cell (spec M4 T3). Public: any ship that
## reaches the cell may take it, no cargo slot needed.

## From VoyageState.next_bottle_id (not the shared id allocator).
var id: int = 0
var tile: Vector2i = Vector2i.ZERO
var expires_tick: int = 0
## -1 for an ordinary bottle, else the trailing captain it was placed for
## (informational and for presentation).
var for_captain_id: int = -1


func to_dict() -> Dictionary:
	return {"id": id, "tile": [tile.x, tile.y], "expires_tick": expires_tick,
		"for_captain_id": for_captain_id}


## Returns null on any malformed or out-of-range field.
static func from_dict(d: Dictionary) -> Bottle:
	for key: String in ["id", "expires_tick", "for_captain_id"]:
		if not SimDict.has_num(d, key):
			return null
	if not CellCodec.is_cell(d.get("tile", null)):
		return null
	var b := Bottle.new()
	b.id = int(d["id"])
	b.tile = CellCodec.to_cell(d["tile"])
	b.expires_tick = int(d["expires_tick"])
	b.for_captain_id = int(d["for_captain_id"])
	if b.id < 1 or b.expires_tick < 0 or b.for_captain_id < -1 or b.for_captain_id == 0:
		return null
	return b
