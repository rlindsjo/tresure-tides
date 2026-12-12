class_name TreasureOptions
extends RefCounted
## Where inland loot may lie: every SAND or GRASS island tile within a number
## of land steps of some beach tile (MapRules.TREASURE_MAX_WALK for treasure,
## CRATE_MAX_WALK for wood), with the beaches that reach it ordered by fewest
## steps, then lowest y, then lowest x.

## Candidate tiles, sorted by y then x.
var tiles: Array[Vector2i] = []
## Parallel to `tiles`: beach indices (into the BeachScan) ordered as above.
var beaches: Array[Array] = []
## Parallel to `beaches`: land steps from each of those beaches.
var steps: Array[Array] = []


## The beach chosen for a tile: its position in the option list, the beach
## index in the scan, the stop cell it is worked from and that cell's boat steps.
class Pick extends RefCounted:
	var position: int = -1
	var beach: int = -1
	var cell: Vector2i = Vector2i.ZERO
	var boat: int = 0


static func build(map: SeaMap, scan: BeachScan, land: Dictionary,
		max_walk: int = MapRules.TREASURE_MAX_WALK) -> TreasureOptions:
	var reach: Dictionary = {}  # tile -> Array of [steps, beach index]
	for b: int in scan.tiles.size():
		var found: Dictionary = LandPath.steps_from(map, scan.tiles[b], max_walk, land)
		for t: Vector2i in found:
			if not reach.has(t):
				reach[t] = []
			reach[t].append([found[t], b])
	var out := TreasureOptions.new()
	var cells: Array[Vector2i] = []
	for t: Vector2i in reach:
		cells.append(t)
	cells.sort_custom(func(a: Vector2i, b: Vector2i) -> bool: return a.y < b.y or (a.y == b.y and a.x < b.x))
	for t: Vector2i in cells:
		var entries: Array = reach[t]
		entries.sort_custom(func(a: Array, b: Array) -> bool: return _before(scan, a, b))
		var indices: Array = []
		var counts: Array = []
		for e: Array in entries:
			indices.append(e[1])
			counts.append(e[0])
		out.tiles.append(t)
		out.beaches.append(indices)
		out.steps.append(counts)
	return out


## The cheapest beach among `options` (beach indices, with their land `walks`)
## that has a free stop cell (see BeachScan.free_index), by dig time for
## treasure (`dig`) or fetch time for wood, each with the boat steps of that
## stop cell; ties by lowest y, then lowest x of the beach tile. Null if none.
static func best_free(options: Array, walks: Array, scan: BeachScan, taken: Dictionary,
		docks: Array[Vector2i], dig: bool, legal: Dictionary = {}) -> Pick:
	var best: Pick = null
	var best_cost: int = 0
	for k: int in options.size():
		var b: int = options[k]
		var s: int = scan.free_index(b, taken, docks, legal)
		if s < 0:
			continue
		var boat: int = scan.stop_boats[b][s]
		var cost: int = SimConstants.dig_ticks(walks[k], boat) if dig \
				else SimConstants.fetch_ticks(walks[k], boat)
		var better: bool = best == null or cost < best_cost
		if not better and cost == best_cost:
			var tile: Vector2i = scan.tiles[b]
			var other: Vector2i = scan.tiles[best.beach]
			better = tile.y < other.y or (tile.y == other.y and tile.x < other.x)
		if better:
			best = Pick.new()
			best.position = k
			best.beach = b
			best.cell = scan.stops[b][s]
			best.boat = boat
			best_cost = cost
	return best


static func _before(scan: BeachScan, a: Array, b: Array) -> bool:
	if a[0] != b[0]:
		return a[0] < b[0]
	var ta: Vector2i = scan.tiles[a[1]]
	var tb: Vector2i = scan.tiles[b[1]]
	if ta.y != tb.y:
		return ta.y < tb.y
	return ta.x < tb.x
