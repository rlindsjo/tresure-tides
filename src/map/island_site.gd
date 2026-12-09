class_name IslandSite
extends RefCounted
## An island on the map. `dock` and `pier` are only meaningful when `harbour`
## is true. `pier` lists the water cells from the island edge to the dock (the
## dock excluded), empty when the dock touches the island.

var id: int = 0
var tiles: Array[Vector2i] = []
var harbour: bool = false
var dock: Vector2i = Vector2i.ZERO
var pier: Array[Vector2i] = []


func to_dict() -> Dictionary:
	var cells: Array = []
	for t: Vector2i in tiles:
		cells.append([t.x, t.y])
	var pier_cells: Array = []
	for c: Vector2i in pier:
		pier_cells.append([c.x, c.y])
	return {"id": id, "tiles": cells, "harbour": harbour, "dock": [dock.x, dock.y], "pier": pier_cells}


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
	var pc: Variant = d.get("pier", [])
	if typeof(pc) != TYPE_ARRAY:
		return null
	for c: Variant in pc:
		if not CellCodec.is_cell(c):
			return null
		s.pier.append(CellCodec.to_cell(c))
	return s
