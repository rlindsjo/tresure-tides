class_name TreasureOptions
extends RefCounted
## Where treasure may be buried: every SAND or GRASS island tile within
## MapRules.TREASURE_MAX_WALK land steps of some beach tile, with the beaches
## that reach it ordered by fewest steps, then lowest y, then lowest x.

## Candidate tiles, sorted by y then x.
var tiles: Array[Vector2i] = []
## Parallel to `tiles`: beach indices (into the BeachScan) ordered as above.
var beaches: Array[Array] = []
## Parallel to `beaches`: land steps from each of those beaches.
var steps: Array[Array] = []


static func build(map: SeaMap, scan: BeachScan, land: Dictionary) -> TreasureOptions:
	var reach: Dictionary = {}  # tile -> Array of [steps, beach index]
	for b: int in scan.tiles.size():
		var found: Dictionary = LandPath.steps_from(map, scan.tiles[b], MapRules.TREASURE_MAX_WALK, land)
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


## The first beach in `options` (indices, best first) whose landing is not in
## `taken` (a Dictionary keyed by cell) and keeps MapRules.LOOT_DOCK_MIN_CHEBYSHEV
## from every cell of `docks`. Returns its position in `options`, or -1.
static func nearest_free(options: Array, scan: BeachScan, taken: Dictionary, docks: Array[Vector2i]) -> int:
	for k: int in options.size():
		var landing: Vector2i = scan.landings[options[k]]
		if taken.has(landing):
			continue
		var clear: bool = true
		for d: Vector2i in docks:
			if maxi(absi(landing.x - d.x), absi(landing.y - d.y)) < MapRules.LOOT_DOCK_MIN_CHEBYSHEV:
				clear = false
		if clear:
			return k
	return -1


static func _before(scan: BeachScan, a: Array, b: Array) -> bool:
	if a[0] != b[0]:
		return a[0] < b[0]
	var ta: Vector2i = scan.tiles[a[1]]
	var tb: Vector2i = scan.tiles[b[1]]
	if ta.y != tb.y:
		return ta.y < tb.y
	return ta.x < tb.x
