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
## Id of the island each beach tile belongs to.
var island_ids: Array[int] = []
var boats: Array[int] = []
## Per beach: every legal stop cell, best first, and its boat steps.
var stops: Array[Array] = []
var stop_boats: Array[Array] = []


## The cells a ship may stop on to work loot: open cells inside the map edge
## ring, reachable through `reach` (a field from home dock 0), outside home
## waters, and not docks. A Dictionary whose keys are the cells.
static func legal_stops(map: SeaMap, reach: DistanceField) -> Dictionary:
	var out: Dictionary = {}
	var mask: PackedByteArray = Passability.open_mask(map)
	var limit: int = HomePlacer.HOME_RADIUS * HomePlacer.HOME_RADIUS
	var docks: Array[Vector2i] = Passability.all_docks(map)
	for y: int in range(1, map.height - 1):
		for x: int in range(1, map.width - 1):
			var c := Vector2i(x, y)
			if mask[y * map.width + x] == 0 or docks.has(c) or not reach.is_reachable(c):
				continue
			var home: bool = false
			for dock: Vector2i in map.home_docks:
				if (c - dock).length_squared() <= limit:
					home = true
			if not home:
				out[c] = true
	return out


## The per-cell form of the stop rules for loot work (M2e): an open cell
## (Passability.is_open) inside the map edge ring, not a dock or pier cell,
## outside home waters and at least MapRules.LOOT_DOCK_MIN_CHEBYSHEV from every
## dock. Reachability is not part of it.
static func is_legal_stop(map: SeaMap, cell: Vector2i) -> bool:
	return is_legal_stop_clear_of(map, cell, Passability.all_docks(map))


## `is_legal_stop` with the Chebyshev rule applied to `clear_of` only: wrecks and
## treasure keep clear of every dock, wood crates only of the home docks (as the
## map generator places them), so a reference stop is always legal.
static func is_legal_stop_clear_of(map: SeaMap, cell: Vector2i, clear_of: Array[Vector2i]) -> bool:
	if cell.x < 1 or cell.y < 1 or cell.x > map.width - 2 or cell.y > map.height - 2:
		return false
	if not Passability.is_open(map, cell) or Passability.is_dock(map, cell):
		return false
	var limit: int = HomePlacer.HOME_RADIUS * HomePlacer.HOME_RADIUS
	for dock: Vector2i in map.home_docks:
		if (cell - dock).length_squared() <= limit:
			return false
	for dock: Vector2i in clear_of:
		if maxi(absi(cell.x - dock.x), absi(cell.y - dock.y)) < MapRules.LOOT_DOCK_MIN_CHEBYSHEV:
			return false
	return true


## `open` is a Dictionary whose keys are the open cells a ship may stop on
## (see `legal_stops`).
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
			out.island_ids.append(isl.id)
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


## Position in `stops[beach]` of the best stop cell that is not in `taken` (a
## Dictionary keyed by cell), keeps MapRules.LOOT_DOCK_MIN_CHEBYSHEV from every
## cell of `docks` and, if `legal` is not empty, is a key of `legal`. -1 if none.
func free_index(beach: int, taken: Dictionary, docks: Array[Vector2i], legal: Dictionary = {}) -> int:
	var cells: Array = stops[beach]
	for k: int in cells.size():
		var c: Vector2i = cells[k]
		if taken.has(c) or (not legal.is_empty() and not legal.has(c)):
			continue
		var clear: bool = true
		for d: Vector2i in docks:
			if maxi(absi(c.x - d.x), absi(c.y - d.y)) < MapRules.LOOT_DOCK_MIN_CHEBYSHEV:
				clear = false
		if clear:
			return k
	return -1
