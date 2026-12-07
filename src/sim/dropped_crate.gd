class_name DroppedCrate
extends RefCounted
## Cargo knocked off a ship or merchant by a paint hit; floats where it fell
## until a ship with a free slot grabs it or it expires (spec M3 T3).

const SOURCE_SHIP: String = "ship"
const SOURCE_MERCHANT: String = "merchant"

## From VoyageState.next_drop_id (not the shared id allocator).
var id: int = 0
var position: Vector2 = Vector2.ZERO
## "wood" or "fish".
var kind: String = "wood"
var expires_tick: int = 0
## Where it came from, so raid income can be traced: "ship" or "merchant".
var source: String = SOURCE_SHIP
## The captain whose ship dropped it; -1 for a merchant.
var source_captain_id: int = -1


func to_dict() -> Dictionary:
	return {
		"id": id, "position": [position.x, position.y], "kind": kind,
		"expires_tick": expires_tick, "source": source,
		"source_captain_id": source_captain_id,
	}


## Returns null on any malformed or out-of-range field.
static func from_dict(d: Dictionary) -> DroppedCrate:
	for key: String in ["id", "expires_tick", "source_captain_id"]:
		if not SimDict.has_num(d, key):
			return null
	var pos: Variant = SimDict.to_vec2(d.get("position", null))
	var kind_in: Variant = d.get("kind", null)
	var source_in: Variant = d.get("source", null)
	if pos == null or not kind_in is String or not Cargo.KINDS.has(kind_in) \
			or not source_in is String or (source_in != SOURCE_SHIP and source_in != SOURCE_MERCHANT):
		return null
	var c := DroppedCrate.new()
	c.id = int(d["id"])
	c.position = pos
	c.kind = kind_in
	c.expires_tick = int(d["expires_tick"])
	c.source = source_in
	c.source_captain_id = int(d["source_captain_id"])
	if c.id < 1 or c.expires_tick < 0:
		return null
	return c
