class_name NavGrid
extends RefCounted
## Sea pathfinding over a SeaMap. Diagonal steps only when both orthogonal
## neighbours are sea (no corner cutting).

var _grid: AStarGrid2D = AStarGrid2D.new()


func _init(map: SeaMap) -> void:
	_grid.region = Rect2i(0, 0, map.width, map.height)
	_grid.cell_size = Vector2.ONE
	_grid.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
	_grid.default_compute_heuristic = AStarGrid2D.HEURISTIC_OCTILE
	_grid.default_estimate_heuristic = AStarGrid2D.HEURISTIC_OCTILE
	_grid.update()
	for y: int in map.height:
		for x: int in map.width:
			if not Passability.is_open(map, Vector2i(x, y)):
				_grid.set_point_solid(Vector2i(x, y), true)


func is_sailable(cell: Vector2i) -> bool:
	return _grid.is_in_boundsv(cell) and not _grid.is_point_solid(cell)


## Cells from `from` to `to`, both included. Empty if either end is not
## sailable or no route exists. from == to gives [from].
func find_path(from: Vector2i, to: Vector2i) -> Array[Vector2i]:
	var result: Array[Vector2i] = []
	if not is_sailable(from) or not is_sailable(to):
		return result
	for cell: Vector2i in _grid.get_id_path(from, to):
		result.append(cell)
	return result
