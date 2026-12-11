class_name NavGrid
extends RefCounted
## Sea pathfinding over the open cells of a SeaMap (Passability). Diagonal
## steps only when both orthogonal neighbours are open (no corner cutting). A
## dock is a path end: a route enters it from, and leaves it to, one of its
## approach cells (an open orthogonal neighbour), never across it.

const _ORTHO: Array[Vector2i] = [Vector2i(0, -1), Vector2i(1, 0), Vector2i(0, 1), Vector2i(-1, 0)]

var _grid: AStarGrid2D = AStarGrid2D.new()
## Dock cell -> its approach cells (Array[Vector2i]), N, E, S, W.
var _docks: Dictionary = {}


func _init(map: SeaMap) -> void:
	_grid.region = Rect2i(0, 0, map.width, map.height)
	_grid.cell_size = Vector2.ONE
	_grid.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
	_grid.default_compute_heuristic = AStarGrid2D.HEURISTIC_OCTILE
	_grid.default_estimate_heuristic = AStarGrid2D.HEURISTIC_OCTILE
	_grid.update()
	var open: PackedByteArray = Passability.open_mask(map)
	for y: int in map.height:
		for x: int in map.width:
			if open[y * map.width + x] == 0:
				_grid.set_point_solid(Vector2i(x, y), true)
	var docks: Array[Vector2i] = Passability.all_docks(map)
	for d: Vector2i in docks:
		if map.is_sailable(d):
			_grid.set_point_solid(d, true)
	for d: Vector2i in docks:
		if map.is_sailable(d):
			var approach: Array[Vector2i] = []
			for s: Vector2i in _ORTHO:
				if _grid.is_in_boundsv(d + s) and not _grid.is_point_solid(d + s):
					approach.append(d + s)
			_docks[d] = approach


## True if a ship may be on `cell`: an open cell or a dock.
func is_sailable(cell: Vector2i) -> bool:
	return _grid.is_in_boundsv(cell) and (not _grid.is_point_solid(cell) or _docks.has(cell))


## True if `cell` is a dock (a path end).
func is_dock(cell: Vector2i) -> bool:
	return _docks.has(cell)


## Cells from `from` to `to`, both included. Empty if either end is not
## sailable or no route exists. from == to gives [from]. A dock end is reached
## through (or left through) its approach cell with the shortest route.
func find_path(from: Vector2i, to: Vector2i) -> Array[Vector2i]:
	var result: Array[Vector2i] = []
	if not is_sailable(from) or not is_sailable(to):
		return result
	if from == to:
		result.append(from)
		return result
	var starts: Array[Vector2i] = _entries(from)
	var goals: Array[Vector2i] = _entries(to)
	var best: Array[Vector2i] = []
	# The entry pair is chosen by cell count, not movement cost: a route with
	# more diagonals can cost less yet is not preferred.
	for a: Vector2i in starts:
		for b: Vector2i in goals:
			var path: Array[Vector2i] = []
			for cell: Vector2i in _grid.get_id_path(a, b):
				path.append(cell)
			if not path.is_empty() and (best.is_empty() or path.size() < best.size()):
				best = path
	if best.is_empty():
		return result
	if _docks.has(from):
		result.append(from)
	result.append_array(best)
	if _docks.has(to):
		result.append(to)
	return result


## `cell` itself, or the approach cells when it is a dock.
func _entries(cell: Vector2i) -> Array[Vector2i]:
	if _docks.has(cell):
		var out: Array[Vector2i] = []
		out.assign(_docks[cell])
		return out
	return [cell]
