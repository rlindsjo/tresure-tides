class_name BeachScan
extends RefCounted
## The beach tiles of a map and the stop cells each one is worked from.
##
## A beach tile is a SAND tile of an island in `map.islands` (home islands are
## not in that list) with at least one legal stop cell: a cell of the `open`
## set (open cells reachable from home dock 0 and outside home waters) that is
## not a dock or pier cell and lies at most MapRules.MAX_BOAT_TILES boat steps
## (BoatPath) from a shore cell of the tile. The stop cells of a beach are
## ordered by boat steps, then lowest y, then lowest x. Many beaches can share
## a stop cell, so capacity checks use `distinct_stops`.
##
## `tiles`, `landings` (the best stop cell), `boats` (its boat steps), `stops`
## and `stop_boats` are parallel, in island then tile order.

var tiles: Array[Vector2i] = []
var landings: Array[Vector2i] = []
var boats: Array[int] = []
## Per beach: every legal stop cell, best first, and its boat steps.
var stops: Array[Array] = []
var stop_boats: Array[Array] = []


## `open` is a Dictionary whose keys are the open cells a ship may stop on.
static func scan(map: SeaMap, open: Dictionary) -> BeachScan:
	var out := BeachScan.new()
	var banned: Dictionary = {}
	for d: Vector2i in Passability.all_docks(map):
		banned[d] = true
	for isl: IslandSite in map.islands:
		for t: Vector2i in isl.tiles:
			if map.get_kind(t) != TileKind.Kind.SAND:
				continue
			var found: Array = stops_for(map, t, open, banned)
			if found.is_empty():
				continue
			var cells: Array[Vector2i] = []
			var steps: Array[int] = []
			for e: Array in found:
				cells.append(e[1])
				steps.append(e[0])
			out.tiles.append(t)
			out.landings.append(cells[0])
			out.boats.append(steps[0])
			out.stops.append(cells)
			out.stop_boats.append(steps)
	return out


## The legal stop cells of one beach tile as [boat steps, cell] entries, best
## first. `banned` holds cells never used (docks).
static func stops_for(map: SeaMap, beach: Vector2i, open: Dictionary, banned: Dictionary = {}) -> Array:
	var dist: Dictionary = {}
	var queue: Array[Vector2i] = []
	for c: Vector2i in BoatPath.shore_cells(map, beach):
		dist[c] = 0
		queue.append(c)
	var head: int = 0
	var found: Array = []
	while head < queue.size():
		var c: Vector2i = queue[head]
		head += 1
		var steps: int = dist[c]
		if steps > 0 and open.has(c) and not banned.has(c):
			found.append([steps, c])
		if steps >= MapRules.MAX_BOAT_TILES:
			continue
		for d: Vector2i in BoatPath.STEPS:
			var n: Vector2i = c + d
			if not dist.has(n) and map.is_sailable(n):
				dist[n] = steps + 1
				queue.append(n)
	found.sort_custom(func(a: Array, b: Array) -> bool:
		if a[0] != b[0]:
			return a[0] < b[0]
		if a[1].y != b[1].y:
			return a[1].y < b[1].y
		return a[1].x < b[1].x)
	return found


## Number of different cells among every beach's stop cells.
func distinct_stops() -> int:
	var seen: Dictionary = {}
	for list: Array in stops:
		for c: Vector2i in list:
			seen[c] = true
	return seen.size()
