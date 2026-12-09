class_name Passability
extends RefCounted
## The one rule for "can a ship be on this cell". NavGrid, DistanceField,
## MapFairness, ship purchase, order picking and merchants all ask here.
##
## A cell is open when it is in bounds and SEA, and either every one of its 8
## neighbours is SEA or outside the map (the shore buffer), or it is a dock
## cell. Pier cells (the water cells of a pier, never the dock) are closed.
## There is no cache: tests and code assign tiles and docks directly.

const _ORTHO: Array[Vector2i] = [Vector2i(0, -1), Vector2i(1, 0), Vector2i(0, 1), Vector2i(-1, 0)]
## Returned by `nearest_open` when no open cell lies in range.
const NO_CELL: Vector2i = Vector2i(-1, -1)


## True if a ship may be on `cell`.
static func is_open(map: SeaMap, cell: Vector2i) -> bool:
	if not map.is_sailable(cell):
		return false
	if _buffer_clear(map, cell):
		return not is_pier(map, cell) or is_dock(map, cell)
	return is_dock(map, cell)


## True for every cell of `map` that is open, row-major (1 = open). Same answer
## as `is_open` per cell, computed in one pass.
static func open_mask(map: SeaMap) -> PackedByteArray:
	var w: int = map.width
	var h: int = map.height
	var mask: PackedByteArray = PackedByteArray()
	mask.resize(w * h)
	for y: int in h:
		for x: int in w:
			if map.tiles[y * w + x] == TileKind.Kind.SEA and _buffer_clear(map, Vector2i(x, y)):
				mask[y * w + x] = 1
	for pier: Variant in _all_piers(map):
		for c: Vector2i in pier:
			if map.in_bounds(c):
				mask[c.y * w + c.x] = 0
	for d: Vector2i in all_docks(map):
		if map.is_sailable(d):
			mask[d.y * w + d.x] = 1
	return mask


## SEA cell with all 8 neighbours SEA or outside the map (the dock exception
## and piers are not applied).
static func buffer_clear(map: SeaMap, cell: Vector2i) -> bool:
	return map.is_sailable(cell) and _buffer_clear(map, cell)


static func _buffer_clear(map: SeaMap, cell: Vector2i) -> bool:
	for dy: int in range(-1, 2):
		for dx: int in range(-1, 2):
			var n := Vector2i(cell.x + dx, cell.y + dy)
			if map.in_bounds(n) and not TileKind.is_sailable(map.tiles[n.y * map.width + n.x]):
				return false
	return true


## True if `cell` is a home dock or the dock of a harbour island.
static func is_dock(map: SeaMap, cell: Vector2i) -> bool:
	if map.home_docks.has(cell):
		return true
	for isl: IslandSite in map.islands:
		if isl.harbour and isl.dock == cell:
			return true
	return false


## Every home dock and harbour dock, home docks first.
static func all_docks(map: SeaMap) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	out.append_array(map.home_docks)
	for isl: IslandSite in map.islands:
		if isl.harbour:
			out.append(isl.dock)
	return out


## True if `cell` is a pier cell of a home dock or a harbour island.
static func is_pier(map: SeaMap, cell: Vector2i) -> bool:
	for pier: Variant in _all_piers(map):
		if (pier as Array).has(cell):
			return true
	return false


static func _all_piers(map: SeaMap) -> Array:
	var out: Array = []
	for pier: Variant in map.home_piers:
		out.append(pier)
	for isl: IslandSite in map.islands:
		if isl.harbour and not isl.pier.is_empty():
			out.append(isl.pier)
	return out


## The approach cells of a dock: orthogonal neighbours that are open by the
## buffer rule (not pier cells, not docks). `extra_pier` lists the pier cells
## of a dock that is not on the map yet. A dock is useful only if this is not
## empty and the cell is reachable.
static func approach_cells(map: SeaMap, dock: Vector2i, extra_pier: Array = []) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	for d: Vector2i in _ORTHO:
		var n: Vector2i = dock + d
		if map.is_sailable(n) and _buffer_clear(map, n) and not extra_pier.has(n) \
				and not is_pier(map, n) and not is_dock(map, n):
			out.append(n)
	return out




## The open cell nearest to `cell` (squared distance) within `reach` cells
## (Chebyshev); `cell` itself if it is open. Ties go to the lower y, then the
## lower x. `NO_CELL` if none.
static func nearest_open(map: SeaMap, cell: Vector2i, reach: int) -> Vector2i:
	var best: Vector2i = NO_CELL
	var best_d: int = -1
	for dy: int in range(-reach, reach + 1):
		for dx: int in range(-reach, reach + 1):
			var p := Vector2i(cell.x + dx, cell.y + dy)
			if not is_open(map, p):
				continue
			var d: int = dx * dx + dy * dy
			if best_d < 0 or d < best_d:
				best_d = d
				best = p
	return best
