class_name WreckSite
extends RefCounted
## A wreck on a sea tile. cargo entries are "wood" or "fish".

var id: int = 0
var tile: Vector2i = Vector2i.ZERO
var cargo: Array[String] = []
var gold: int = 0
var map_piece: bool = false


func to_dict() -> Dictionary:
	var items: Array = []
	for c: String in cargo:
		items.append(c)
	return {"id": id, "tile": [tile.x, tile.y], "cargo": items, "gold": gold, "map_piece": map_piece}


## Returns null if the tile is not a 2-element array.
static func from_dict(d: Dictionary) -> WreckSite:
	var w := WreckSite.new()
	w.id = int(d.get("id", 0))
	var t: Variant = d.get("tile", [0, 0])
	if not CellCodec.is_cell(t):
		return null
	w.tile = CellCodec.to_cell(t)
	for c: Variant in d.get("cargo", []):
		w.cargo.append(str(c))
	w.gold = int(d.get("gold", 0))
	w.map_piece = bool(d.get("map_piece", false))
	return w
