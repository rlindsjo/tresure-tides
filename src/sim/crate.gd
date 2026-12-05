class_name Crate
extends RefCounted
## A floating crate at a crate point. `respawn_at` is the tick at which it
## reappears after being collected, or -1 while it is present.

const KINDS: Array[String] = ["wood", "fish"]

var id: int = 0
var tile: Vector2i = Vector2i.ZERO
var kind: String = "wood"
var respawn_at: int = -1


func is_present() -> bool:
	return respawn_at < 0


func to_dict() -> Dictionary:
	return {"id": id, "tile": [tile.x, tile.y], "kind": kind, "respawn_at": respawn_at}


## Returns null on any malformed field.
static func from_dict(d: Dictionary) -> Crate:
	if not SimDict.has_num(d, "id") or not SimDict.has_num(d, "respawn_at"):
		return null
	if not CellCodec.is_cell(d.get("tile", null)):
		return null
	var k: Variant = d.get("kind", null)
	if not k is String or not KINDS.has(k):
		return null
	var c := Crate.new()
	c.id = int(d["id"])
	c.tile = CellCodec.to_cell(d["tile"])
	c.kind = k
	c.respawn_at = int(d["respawn_at"])
	return c
