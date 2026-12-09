class_name IslandPlacer
extends RefCounted
## Scatters the 10 to 16 islands over the map. `blocked` marks cells where land
## may not go (edge margin, home waters, home islands plus one tile of sea
## around them); every placed island blocks itself and its ISLAND_GAP-tile surround, so
## islands are always at least ISLAND_GAP sea tiles apart (the shore buffer keeps a lane open).

const PLACE_TRIES: int = 60
const MIN_ISLAND_TILES: int = 3


## Adds islands (ids 0..n-1, not harbours yet) to the map and paints them.
## Returns false if fewer than MapRules.ISLANDS_MIN fit.
static func place(map: SeaMap, rng: SeededRandom, blocked: PackedByteArray) -> bool:
	var want: int = rng.randi_range(MapRules.ISLANDS_MIN, MapRules.ISLANDS_MAX)
	var w: int = map.width
	var h: int = map.height
	for _i: int in want:
		var allowed: PackedByteArray = _allowed(blocked)
		for _t: int in PLACE_TRIES:
			var start := Vector2i(rng.randi_range(0, w - 1), rng.randi_range(0, h - 1))
			if blocked[start.y * w + start.x] == 1:
				continue
			var size: int = IslandShaper.random_size(rng)
			var cells: Array[Vector2i] = IslandShaper.grow(rng, w, h, start, size, allowed)
			if cells.size() < maxi(MIN_ISLAND_TILES, int(size * 0.5)):
				continue
			var isl := IslandSite.new()
			isl.id = map.islands.size()
			isl.tiles = cells
			map.islands.append(isl)
			IslandShaper.paint(map, rng, cells)
			block_around(blocked, w, h, cells, MapRules.ISLAND_GAP)
			break
	return map.islands.size() >= MapRules.ISLANDS_MIN


## Removes every island with no beach tile that has a legal stop cell
## (BeachScan.legal_stops under `reach`, a field from home dock 0): repaints it
## as sea and renumbers the ids from 0. Returns false if fewer than
## MapRules.ISLANDS_MIN islands remain. Removing land only adds open water, so
## the islands that stay keep their stop cells.
static func remove_without_stop(map: SeaMap, reach: DistanceField) -> bool:
	var scan: BeachScan = BeachScan.scan(map, BeachScan.legal_stops(map, reach))
	var keep: Array[IslandSite] = []
	for isl: IslandSite in map.islands:
		if scan.island_ids.has(isl.id):
			isl.id = keep.size()
			keep.append(isl)
		else:
			for t: Vector2i in isl.tiles:
				map.set_kind(t, TileKind.Kind.SEA)
	map.islands = keep
	return map.islands.size() >= MapRules.ISLANDS_MIN


## Marks `cells` and everything within `radius` (Chebyshev) as blocked.
static func block_around(blocked: PackedByteArray, w: int, h: int, cells: Array[Vector2i], radius: int) -> void:
	for c: Vector2i in cells:
		for dy: int in range(-radius, radius + 1):
			for dx: int in range(-radius, radius + 1):
				var x: int = c.x + dx
				var y: int = c.y + dy
				if x >= 0 and y >= 0 and x < w and y < h:
					blocked[y * w + x] = 1


## The inverse mask: 1 where land may go.
static func _allowed(blocked: PackedByteArray) -> PackedByteArray:
	var out: PackedByteArray = PackedByteArray()
	out.resize(blocked.size())
	for i: int in blocked.size():
		out[i] = 1 - blocked[i]
	return out
