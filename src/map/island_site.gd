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


static func from_dict(d: Dictionary) -> IslandSite:
	var s := IslandSite.new()
	s.id = int(d.get("id", 0))
	for c: Variant in d.get("tiles", []):
		s.tiles.append(Vector2i(int(c[0]), int(c[1])))
	s.harbour = bool(d.get("harbour", false))
	var dk: Array = d.get("dock", [0, 0])
	s.dock = Vector2i(int(dk[0]), int(dk[1]))
	return s
