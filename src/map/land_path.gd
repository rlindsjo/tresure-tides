class_name LandPath
extends RefCounted
## Walking over island land: 4-neighbour steps over non-ROCK (SAND, GRASS)
## tiles of the islands in `map.islands`. Home islands are not in that list,
## so they are never walkable. Neighbour order is N, E, S, W, so results are
## deterministic. Callers that run many queries on one map can build the land
## set once with `land_tiles` and pass it in.

const _STEPS: Array[Vector2i] = [Vector2i(0, -1), Vector2i(1, 0), Vector2i(0, 1), Vector2i(-1, 0)]


## Set (Dictionary cell -> true) of every walkable tile of the map's islands.
static func land_tiles(map: SeaMap) -> Dictionary:
	var land: Dictionary = {}
	for isl: IslandSite in map.islands:
		for t: Vector2i in isl.tiles:
			if _is_land_kind(map.get_kind(t)):
				land[t] = true
	return land


## Shortest land path from `from` to `to`, both included. Empty if either is
## not land or no path exists. `from == to` gives that one tile.
static func find(map: SeaMap, from: Vector2i, to: Vector2i, land: Dictionary = {}) -> Array[Vector2i]:
	var tiles: Dictionary = land if not land.is_empty() else land_tiles(map)
	var path: Array[Vector2i] = []
	if not tiles.has(from) or not tiles.has(to):
		return path
	var came: Dictionary = {from: from}
	var queue: Array[Vector2i] = [from]
	var head: int = 0
	while head < queue.size() and not came.has(to):
		var c: Vector2i = queue[head]
		head += 1
		for s: Vector2i in _STEPS:
			var n: Vector2i = c + s
			if tiles.has(n) and not came.has(n):
				came[n] = c
				queue.append(n)
	if not came.has(to):
		return path
	var at: Vector2i = to
	while at != from:
		path.append(at)
		at = came[at]
	path.append(from)
	path.reverse()
	return path


## Steps from `beach` to `tile` (0 if they are the same tile); -1 if unreachable.
static func walk_tiles(map: SeaMap, beach: Vector2i, tile: Vector2i, land: Dictionary = {}) -> int:
	return find(map, beach, tile, land).size() - 1


## Steps from `from` to every land tile within `max_steps` (Dictionary cell ->
## steps, `from` itself 0). Empty if `from` is not land.
static func steps_from(map: SeaMap, from: Vector2i, max_steps: int, land: Dictionary = {}) -> Dictionary:
	var tiles: Dictionary = land if not land.is_empty() else land_tiles(map)
	var steps: Dictionary = {}
	if not tiles.has(from):
		return steps
	steps[from] = 0
	var queue: Array[Vector2i] = [from]
	var head: int = 0
	while head < queue.size():
		var c: Vector2i = queue[head]
		head += 1
		if steps[c] >= max_steps:
			continue
		for s: Vector2i in _STEPS:
			var n: Vector2i = c + s
			if tiles.has(n) and not steps.has(n):
				steps[n] = steps[c] + 1
				queue.append(n)
	return steps


static func _is_land_kind(kind: int) -> bool:
	return kind == TileKind.Kind.SAND or kind == TileKind.Kind.GRASS
