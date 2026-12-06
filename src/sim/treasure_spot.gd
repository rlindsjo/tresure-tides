class_name TreasureSpot
extends RefCounted
## A buried treasure; `dug` once someone has taken it. Created from a TreasureSite.
## `access` is the landing cell (sea) a ship stops on, `beach` the sand tile
## the crew lands on, `walk_tiles` the land path length from `beach` to `tile`.

var id: int = 0
var tile: Vector2i = Vector2i.ZERO
var access: Vector2i = Vector2i.ZERO
var beach: Vector2i = Vector2i.ZERO
var walk_tiles: int = 0
var dug: bool = false


static func from_site(site: TreasureSite) -> TreasureSpot:
	var t := TreasureSpot.new()
	t.id = site.id
	t.tile = site.tile
	t.access = site.access
	t.beach = site.beach
	t.walk_tiles = site.walk_tiles
	return t


func to_dict() -> Dictionary:
	return {"id": id, "tile": [tile.x, tile.y], "access": [access.x, access.y],
		"beach": [beach.x, beach.y], "walk_tiles": walk_tiles, "dug": dug}


## Returns null on any malformed field.
static func from_dict(d: Dictionary) -> TreasureSpot:
	if not SimDict.has_num(d, "id") or not SimDict.has_num(d, "walk_tiles") \
			or not d.get("dug", null) is bool:
		return null
	for key: String in ["tile", "access", "beach"]:
		if not CellCodec.is_cell(d.get(key, null)):
			return null
	if int(d["walk_tiles"]) < 0:
		return null
	var t := TreasureSpot.new()
	t.id = int(d["id"])
	t.tile = CellCodec.to_cell(d["tile"])
	t.access = CellCodec.to_cell(d["access"])
	t.beach = CellCodec.to_cell(d["beach"])
	t.walk_tiles = int(d["walk_tiles"])
	t.dug = d["dug"]
	return t
