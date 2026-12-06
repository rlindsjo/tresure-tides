class_name BeachCrateSite
extends RefCounted
## A wood crate on a beach (SAND) tile; `landing` is the sea tile beside it
## where a ship stops to fetch it.

var id: int = 0
var tile: Vector2i = Vector2i.ZERO
var landing: Vector2i = Vector2i.ZERO


func to_dict() -> Dictionary:
	return {"id": id, "tile": [tile.x, tile.y], "landing": [landing.x, landing.y]}


## Returns null if tile or landing is not a 2-element array.
static func from_dict(d: Dictionary) -> BeachCrateSite:
	var s := BeachCrateSite.new()
	s.id = int(d.get("id", 0))
	var t: Variant = d.get("tile", [0, 0])
	var l: Variant = d.get("landing", [0, 0])
	if not CellCodec.is_cell(t) or not CellCodec.is_cell(l):
		return null
	s.tile = CellCodec.to_cell(t)
	s.landing = CellCodec.to_cell(l)
	return s
