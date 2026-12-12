class_name CratePlacer
extends RefCounted
## Places the loot that is not balanced for fairness: 8 to 12 wood crates on
## island land and 6 to 10 fish patch points at sea. Both keep clear of every
## other site cell, spread at least SPACING apart where possible.

const SPACING: int = 3


## Appends to map.beach_crates, then map.crate_points (fish patches).
## `loot` is every wreck and treasure stop cell plus harbour dock cell.
## `used_tiles` are the land tiles of wrecks and treasure. `scan` lists the
## beaches. `reach` is a distance field from home dock 0 on the finished map
## (docks and piers in place); cells it cannot reach are skipped. A crate lies
## on any island land tile within MapRules.CRATE_MAX_WALK land steps of a
## beach tile that has a free legal stop cell; it takes the beach with the
## lowest fetch time. Crate stop cells and fish points keep
## MapRules.LOOT_DOCK_MIN_CHEBYSHEV from every home dock so the port's tap
## area never hides one, and no two sites share a stop cell.
static func place(map: SeaMap, rng: SeededRandom, loot: Array[Vector2i], used_tiles: Array[Vector2i],
		scan: BeachScan, reach: DistanceField) -> void:
	var used: Dictionary = {}
	for c: Vector2i in loot:
		used[c] = true
	for c: Vector2i in map.home_docks:
		used[c] = true
	_place_beach_crates(map, rng, used, used_tiles, scan, reach)
	_place_fish(map, rng, used, reach)


static func _place_beach_crates(map: SeaMap, rng: SeededRandom, used: Dictionary,
		used_tiles: Array[Vector2i], scan: BeachScan, reach: DistanceField) -> void:
	var land: Dictionary = LandPath.land_tiles(map)
	var options: TreasureOptions = TreasureOptions.build(map, scan, land, MapRules.CRATE_MAX_WALK)
	var legal: Dictionary = BeachScan.legal_stops(map, reach)
	var no_docks: Array[Vector2i] = []
	var pool: Array[int] = []
	for i: int in options.tiles.size():
		if used_tiles.has(options.tiles[i]):
			continue
		if TreasureOptions.best_free(options.beaches[i], options.steps[i], scan, used, no_docks, false, legal) != null:
			pool.append(i)
	rng.shuffle(pool)
	var want: int = rng.randi_range(MapRules.BEACH_CRATES_MIN, MapRules.BEACH_CRATES_MAX)
	var tiles: Array[Vector2i] = []
	for spacing: int in [SPACING, 1, 0]:
		for i: int in pool:
			if tiles.size() >= want:
				break
			if tiles.has(options.tiles[i]) or _too_close(tiles, options.tiles[i], spacing):
				continue
			var pick: TreasureOptions.Pick = TreasureOptions.best_free(options.beaches[i],
					options.steps[i], scan, used, no_docks, false, legal)
			if pick == null:
				continue
			var crate := BeachCrateSite.new()
			crate.id = map.beach_crates.size()
			crate.tile = options.tiles[i]
			crate.beach = scan.tiles[pick.beach]
			crate.landing = pick.cell
			crate.walk_tiles = options.steps[i][pick.position]
			crate.boat_tiles = pick.boat
			map.beach_crates.append(crate)
			tiles.append(crate.tile)
			used[pick.cell] = true


static func _place_fish(map: SeaMap, rng: SeededRandom, used: Dictionary, reach: DistanceField) -> void:
	var pool: Array[Vector2i] = []
	for y: int in range(1, map.height - 1):
		for x: int in range(1, map.width - 1):
			var c := Vector2i(x, y)
			if Passability.is_open(map, c) and reach.is_reachable(c) and not used.has(c) and not _near_home_dock(map, c):
				pool.append(c)
	rng.shuffle(pool)
	var want: int = rng.randi_range(MapRules.FISH_POINTS_MIN, MapRules.FISH_POINTS_MAX)
	for spacing: int in [SPACING, 1, 0]:
		for c: Vector2i in pool:
			if map.crate_points.size() >= want:
				return
			if not map.crate_points.has(c) and not _too_close(map.crate_points, c, spacing):
				map.crate_points.append(c)


static func _too_close(placed: Array[Vector2i], c: Vector2i, spacing: int) -> bool:
	for other: Vector2i in placed:
		if maxi(absi(other.x - c.x), absi(other.y - c.y)) < spacing:
			return true
	return false


static func _near_home_dock(map: SeaMap, c: Vector2i) -> bool:
	for d: Vector2i in map.home_docks:
		if maxi(absi(d.x - c.x), absi(d.y - c.y)) < MapRules.LOOT_DOCK_MIN_CHEBYSHEV:
			return true
	return false
