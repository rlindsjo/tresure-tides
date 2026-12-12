class_name Wreck
extends RefCounted
## A wreck with what is left in it. Created from a WreckSite; removed when empty.

var id: int = 0
var tile: Vector2i = Vector2i.ZERO
## The sea cell beside the beach tile where a ship stops to work the wreck.
var landing: Vector2i = Vector2i.ZERO
## Boat steps from `landing` to the shore (M2d); the rowing time of the salvage.
var boat_tiles: int = 0
var cargo: Array[String] = []
var gold: int = 0
var map_piece: bool = false


static func from_site(site: WreckSite) -> Wreck:
	var w := Wreck.new()
	w.id = site.id
	w.tile = site.tile
	w.landing = site.landing
	w.boat_tiles = site.boat_tiles
	w.cargo = site.cargo.duplicate()
	w.gold = site.gold
	w.map_piece = site.map_piece
	return w


func is_empty() -> bool:
	return cargo.is_empty() and gold <= 0 and not map_piece


## True if a ship with `free_slots` free cargo slots would get something out.
func has_loot_for(free_slots: int) -> bool:
	return gold > 0 or map_piece or (free_slots > 0 and not cargo.is_empty())


func to_dict() -> Dictionary:
	var items: Array = []
	for c: String in cargo:
		items.append(c)
	return {"id": id, "tile": [tile.x, tile.y], "landing": [landing.x, landing.y],
		"boat_tiles": boat_tiles, "cargo": items, "gold": gold, "map_piece": map_piece}


## Returns null on any malformed field.
static func from_dict(d: Dictionary) -> Wreck:
	if not SimDict.has_num(d, "id") or not SimDict.has_num(d, "gold"):
		return null
	if not CellCodec.is_cell(d.get("tile", null)) or not CellCodec.is_cell(d.get("landing", null)) \
			or not d.get("map_piece", null) is bool \
			or not d.get("cargo", null) is Array \
			or not CellCodec.is_count(d.get("boat_tiles", null)) \
			or int(d["boat_tiles"]) > MapRules.MAX_BOAT_TILES:
		return null
	var w := Wreck.new()
	w.id = int(d["id"])
	w.tile = CellCodec.to_cell(d["tile"])
	w.landing = CellCodec.to_cell(d["landing"])
	w.boat_tiles = int(d["boat_tiles"])
	w.gold = int(d["gold"])
	w.map_piece = d["map_piece"]
	for item: Variant in d["cargo"]:
		if not item is String or not Cargo.KINDS.has(item):
			return null
		w.cargo.append(item)
	return w
