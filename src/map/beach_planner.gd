class_name BeachPlanner
extends RefCounted
## Dynamic beaching (M2e): where a ship may stop to work a loot site, and which
## stop it takes. Pure and deterministic; the simulation and the AI ask the same
## functions.
##
## A candidate is a legal stop (BeachScan.is_legal_stop) 1..MAX_BOAT_TILES boat
## steps from a SAND beach tile that is at most `cap_walk` land steps (LandPath)
## from the site's tile. Real path lengths, never straight lines.

## Squared map distance of a "close" ship, see `is_close`.
const _CLOSE_SQ: float = MapRules.DIRECT_CONTACT_TILES * MapRules.DIRECT_CONTACT_TILES


## Every candidate for a site on `site_tile`, in stable order: beaches by y then
## x, stops of a beach by boat steps, then y, then x. `fixed_ticks` is the
## site's fixed work time (salvage, fetch or dig base), added to `trip_ticks`.
## `land` is an optional `LandPath.land_tiles(map)` set for repeated calls.
## `harbour_clear` keeps stops LOOT_DOCK_MIN_CHEBYSHEV from harbour docks too
## (wrecks and treasure); wood crates pass false, as their reference stops only
## keep clear of home docks.
static func candidates(map: SeaMap, site_tile: Vector2i, cap_walk: int, fixed_ticks: int = 0,
		land: Dictionary = {}, harbour_clear: bool = true) -> Array[BeachOption]:
	var out: Array[BeachOption] = []
	var land_set: Dictionary = land if not land.is_empty() else LandPath.land_tiles(map)
	var walks: Dictionary = _beaches(map, site_tile, cap_walk, land_set)
	var beaches: Array[Vector2i] = []
	for t: Variant in walks:
		beaches.append(t)
	var docks: Array[Vector2i] = Passability.all_docks(map) if harbour_clear else map.home_docks
	var legal: Dictionary = {}  # cell -> bool, shared by every beach
	for beach: Vector2i in beaches:
		for entry: Array in _stops_of(map, beach, docks, legal):
			var o := BeachOption.new()
			o.stop = entry[1]
			o.beach = beach
			o.boat = entry[0]
			o.walk = walks[beach]
			o.trip_ticks = fixed_ticks + SimConstants.row_ticks(o.boat) \
				+ 2 * o.walk * SimConstants.WALK_TICKS_PER_TILE
			out.append(o)
	return out


## The SAND tiles within `cap_walk` land steps of `site_tile` as a Dictionary
## tile -> steps, keys in y then x order.
static func _beaches(map: SeaMap, site_tile: Vector2i, cap_walk: int, land: Dictionary) -> Dictionary:
	var walks: Dictionary = LandPath.steps_from(map, site_tile, cap_walk, land)
	var tiles: Array[Vector2i] = []
	for t: Variant in walks:
		if map.get_kind(t) == TileKind.Kind.SAND:
			tiles.append(t)
	tiles.sort_custom(func(a: Vector2i, b: Vector2i) -> bool:
		return a.x < b.x if a.y == b.y else a.y < b.y)
	var out: Dictionary = {}
	for t: Vector2i in tiles:
		out[t] = walks[t]
	return out


## True if `candidates` would return at least one option (stops at the first).
static func has_candidate(map: SeaMap, site_tile: Vector2i, cap_walk: int,
		land: Dictionary = {}, harbour_clear: bool = true) -> bool:
	var land_set: Dictionary = land if not land.is_empty() else LandPath.land_tiles(map)
	var docks: Array[Vector2i] = Passability.all_docks(map) if harbour_clear else map.home_docks
	var legal: Dictionary = {}
	for beach: Vector2i in _beaches(map, site_tile, cap_walk, land_set).keys():
		if not _stops_of(map, beach, docks, legal).is_empty():
			return true
	return false


## Legal stops of one beach tile as [boat steps, cell], by steps, y, x (the same
## breadth-first search over SEA cells as `BeachScan.stops_for`).
static func _stops_of(map: SeaMap, beach: Vector2i, docks: Array[Vector2i],
		legal: Dictionary) -> Array:
	var dist: Dictionary = {}
	var queue: Array[Vector2i] = []
	for c: Vector2i in BoatPath.shore_cells(map, beach):
		dist[c] = 0
		queue.append(c)
	var found: Array = []
	var head: int = 0
	while head < queue.size():
		var c: Vector2i = queue[head]
		head += 1
		var steps: int = dist[c]
		if steps > 0:
			if not legal.has(c):
				legal[c] = BeachScan.is_legal_stop_clear_of(map, c, docks)
			if legal[c]:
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


## The candidate a ship at `from_cell` takes: lowest by (squared distance from
## `from_cell` to the stop, trip_ticks, stop y, stop x, beach y, beach x) among
## those whose stop `reachable` (a Callable taking a cell, returning bool)
## accepts. Null if none.
static func pick(options: Array[BeachOption], from_cell: Vector2i, reachable: Callable) -> BeachOption:
	var sorted: Array[BeachOption] = options.duplicate()
	sorted.sort_custom(func(a: BeachOption, b: BeachOption) -> bool:
		var da: int = (a.stop - from_cell).length_squared()
		var db: int = (b.stop - from_cell).length_squared()
		if da != db:
			return da < db
		if a.trip_ticks != b.trip_ticks:
			return a.trip_ticks < b.trip_ticks
		if a.stop.y != b.stop.y:
			return a.stop.y < b.stop.y
		if a.stop.x != b.stop.x:
			return a.stop.x < b.stop.x
		if a.beach.y != b.beach.y:
			return a.beach.y < b.beach.y
		return a.beach.x < b.beach.x)
	for o: BeachOption in sorted:
		if reachable.call(o.stop):
			return o
	return null


## One flood from `from_cell` that answers "can the ship sail to this stop" for every
## stop of `options` (read only those cells: `is_reachable`). It stops once all the
## stops are settled, so a ship near its site floods only a small area.
static func reach_field(map: SeaMap, from_cell: Vector2i, options: Array[BeachOption]) -> DistanceField:
	var stops: Array[Vector2i] = []
	var seen: Dictionary = {}
	for o: BeachOption in options:
		if not seen.has(o.stop):
			seen[o.stop] = true
			stops.append(o.stop)
	return DistanceField.from_until(map, from_cell, stops, stops.size())


## True if `from_pos` (tile units) is within MapRules.DIRECT_CONTACT_TILES of the
## centre of any tile of `island` (exactly that far counts). False for null.
static func is_close(_map: SeaMap, island: IslandSite, from_pos: Vector2) -> bool:
	if island == null:
		return false
	for t: Vector2i in island.tiles:
		if from_pos.distance_squared_to(Vector2(t) + Vector2(0.5, 0.5)) <= _CLOSE_SQ:
			return true
	return false


## The island of `map.islands` that holds `tile`, or null.
static func island_of(map: SeaMap, tile: Vector2i) -> IslandSite:
	for island: IslandSite in map.islands:
		if island.tiles.has(tile):
			return island
	return null
