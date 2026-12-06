class_name TreasureSite
extends RefCounted
## A buried treasure on a SAND or GRASS tile of an island. `access` is the
## landing cell: the sea tile beside `beach`, the SAND tile the crew lands on.
## `walk_tiles` is the land path length from `beach` to `tile` (0 when they
## are the same tile).

var id: int = 0
var tile: Vector2i = Vector2i.ZERO
var access: Vector2i = Vector2i.ZERO
var beach: Vector2i = Vector2i.ZERO
var walk_tiles: int = 0


func to_dict() -> Dictionary:
	return {"id": id, "tile": [tile.x, tile.y], "access": [access.x, access.y],
		"beach": [beach.x, beach.y], "walk_tiles": walk_tiles}


## Returns null if tile, access or beach is not a 2-element array.
static func from_dict(d: Dictionary) -> TreasureSite:
	var s := TreasureSite.new()
	s.id = int(d.get("id", 0))
	var t: Variant = d.get("tile", [0, 0])
	var a: Variant = d.get("access", [0, 0])
	var b: Variant = d.get("beach", [0, 0])
	if not CellCodec.is_cell(t) or not CellCodec.is_cell(a) or not CellCodec.is_cell(b):
		return null
	s.tile = CellCodec.to_cell(t)
	s.access = CellCodec.to_cell(a)
	s.beach = CellCodec.to_cell(b)
	s.walk_tiles = int(d.get("walk_tiles", 0))
	return s
