class_name BeachCrateSite
extends RefCounted
## A wood crate on a SAND or GRASS tile of an island, up to
## MapRules.CRATE_MAX_WALK land steps from `beach` (a SAND tile). `landing` is
## the stop cell where a ship fetches it: the open sea cell that serves
## `beach`, `boat_tiles` boat steps from the shore (see BoatPath).
## `walk_tiles` is the land path length from `beach` to `tile`.

var id: int = 0
var tile: Vector2i = Vector2i.ZERO
var landing: Vector2i = Vector2i.ZERO
var beach: Vector2i = Vector2i.ZERO
var walk_tiles: int = 0
var boat_tiles: int = 1


func to_dict() -> Dictionary:
	return {"id": id, "tile": [tile.x, tile.y], "landing": [landing.x, landing.y],
		"beach": [beach.x, beach.y], "walk_tiles": walk_tiles, "boat_tiles": boat_tiles}


## Returns null if a cell is not a 2-element array, or walk_tiles or
## boat_tiles is missing or not a whole number of at least 0.
static func from_dict(d: Dictionary) -> BeachCrateSite:
	var s := BeachCrateSite.new()
	s.id = int(d.get("id", 0))
	var t: Variant = d.get("tile", [0, 0])
	var l: Variant = d.get("landing", [0, 0])
	var b: Variant = d.get("beach", null)
	if not CellCodec.is_cell(t) or not CellCodec.is_cell(l) or not CellCodec.is_cell(b) \
			or not CellCodec.is_count(d.get("walk_tiles", null)) \
			or not CellCodec.is_count(d.get("boat_tiles", null)):
		return null
	s.tile = CellCodec.to_cell(t)
	s.landing = CellCodec.to_cell(l)
	s.beach = CellCodec.to_cell(b)
	s.walk_tiles = int(d["walk_tiles"])
	s.boat_tiles = int(d["boat_tiles"])
	return s
