class_name TreasureSite
extends RefCounted
## A buried treasure on a SAND tile; `access` is the sea tile beside it.

var id: int = 0
var tile: Vector2i = Vector2i.ZERO
var access: Vector2i = Vector2i.ZERO


func to_dict() -> Dictionary:
	return {"id": id, "tile": [tile.x, tile.y], "access": [access.x, access.y]}


## Returns null if tile or access is not a 2-element array.
static func from_dict(d: Dictionary) -> TreasureSite:
	var s := TreasureSite.new()
	s.id = int(d.get("id", 0))
	var t: Variant = d.get("tile", [0, 0])
	var a: Variant = d.get("access", [0, 0])
	if not CellCodec.is_cell(t) or not CellCodec.is_cell(a):
		return null
	s.tile = CellCodec.to_cell(t)
	s.access = CellCodec.to_cell(a)
	return s
