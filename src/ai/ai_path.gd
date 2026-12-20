class_name AiPath
extends RefCounted
## Path helper for the AI over the shared NavGrid (built on Passability). Used
## to score distances and check reachability; the sim does the real pathing for
## a SailToCommand. Routes are cached per instance (one per voyage).

var _nav: NavGrid
var _map: SeaMap
var _cache: Dictionary = {}


func _init(map: SeaMap) -> void:
	_nav = NavGrid.new(map)
	_map = map


## The map this helper routes over (static terrain, the same for every captain).
func map() -> SeaMap:
	return _map


## Cells from `from_cell` to `to_cell`, both included; empty if unreachable.
func route(from_cell: Vector2i, to_cell: Vector2i) -> Array[Vector2i]:
	var key: Vector4i = Vector4i(from_cell.x, from_cell.y, to_cell.x, to_cell.y)
	if not _cache.has(key):
		_cache[key] = _nav.find_path(from_cell, to_cell)
	return _cache[key]


## Steps along the route (0 for the same cell), or -1 if there is no route.
func length(from_cell: Vector2i, to_cell: Vector2i) -> int:
	var r: Array[Vector2i] = route(from_cell, to_cell)
	return r.size() - 1 if not r.is_empty() else -1


func is_reachable(from_cell: Vector2i, to_cell: Vector2i) -> bool:
	return length(from_cell, to_cell) >= 0


## The open cell nearest to `cell` within `reach` tiles (Passability.nearest_open),
## or Passability.NO_CELL if none.
func nearest_open(cell: Vector2i, reach: int) -> Vector2i:
	return Passability.nearest_open(_map, cell, reach)
