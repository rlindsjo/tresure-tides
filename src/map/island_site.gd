class_name IslandSite
extends RefCounted
## An island on the map. `dock` is only meaningful when `harbour` is true.

var id: int = 0
var tiles: Array[Vector2i] = []
var harbour: bool = false
var dock: Vector2i = Vector2i.ZERO


func to_dict() -> Dictionary:
	var cells: Array = []
	for t: Vector2i in tiles:
		cells.append([t.x, t.y])
	return {"id": id, "tiles": cells, "harbour": harbour, "dock": [dock.x, dock.y]}


## Returns null if a cell entry is not a 2-element array.
static func from_dict(d: Dictionary) -> IslandSite:
	var s := IslandSite.new()
	s.id = int(d.get("id", 0))
	for c: Variant in d.get("tiles", []):
		if not CellCodec.is_cell(c):
			return null
		s.tiles.append(CellCodec.to_cell(c))
	s.harbour = bool(d.get("harbour", false))
	var dk: Variant = d.get("dock", [0, 0])
	if not CellCodec.is_cell(dk):
		return null
	s.dock = CellCodec.to_cell(dk)
	return s
