class_name BoatPath
extends RefCounted
## The small boat's route over water: from a ship's stop cell to a shore cell
## of a beach tile (a SEA cell orthogonally beside it). SEA cells only, open or
## not, 4-neighbour steps in the order N, E, S, W, found by breadth-first
## search, so the generator, validator and presentation agree on the route.

const STEPS: Array[Vector2i] = [Vector2i(0, -1), Vector2i(1, 0), Vector2i(0, 1), Vector2i(-1, 0)]


## SEA cells orthogonally beside `beach_tile`, in the order N, E, S, W.
static func shore_cells(map: SeaMap, beach_tile: Vector2i) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	for d: Vector2i in STEPS:
		if map.is_sailable(beach_tile + d):
			out.append(beach_tile + d)
	return out


## The shortest path from `from` to the nearest shore cell of `beach_tile`,
## both ends included (one cell if `from` is itself a shore cell). Empty if
## `from` is not SEA or no shore cell can be reached.
static func find(map: SeaMap, from: Vector2i, beach_tile: Vector2i) -> Array[Vector2i]:
	var path: Array[Vector2i] = []
	if not map.is_sailable(from):
		return path
	var shore: Dictionary = {}
	for c: Vector2i in shore_cells(map, beach_tile):
		shore[c] = true
	if shore.is_empty():
		return path
	var came: Dictionary = {from: from}
	var queue: Array[Vector2i] = [from]
	var head: int = 0
	var goal: Vector2i = from
	var found: bool = shore.has(from)
	while not found and head < queue.size():
		var c: Vector2i = queue[head]
		head += 1
		for d: Vector2i in STEPS:
			var n: Vector2i = c + d
			if came.has(n) or not map.is_sailable(n):
				continue
			came[n] = c
			if shore.has(n):
				goal = n
				found = true
				break
			queue.append(n)
	if not found:
		return path
	var at: Vector2i = goal
	while at != from:
		path.append(at)
		at = came[at]
	path.append(from)
	path.reverse()
	return path


## Boat steps from `from` to the beach tile's shore (0 if `from` is a shore
## cell), or -1 if there is no route.
static func tiles(map: SeaMap, from: Vector2i, beach_tile: Vector2i) -> int:
	return find(map, from, beach_tile).size() - 1
