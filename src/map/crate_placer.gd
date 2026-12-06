class_name CratePlacer
extends RefCounted
## Places the loot that is not balanced for fairness: 8 to 12 wood crates on
## beaches and 6 to 10 fish patch points at sea. Both keep clear of every
## other site cell, spread at least SPACING apart where possible.

const SPACING: int = 3


## Appends to map.beach_crates, then map.crate_points (fish patches).
## `loot` is every wreck and treasure landing cell plus harbour dock cell.
## `used_tiles` are the land tiles of wrecks and treasure. `scan` lists the
## beaches. `reach` is a distance field from home dock 0 (cells it cannot
## reach are skipped). Crate landings and fish points keep
## MapRules.LOOT_DOCK_MIN_CHEBYSHEV from every home dock so the port's tap
## area never hides one, and no two sites share a landing cell.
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
	var pool: Array[int] = []
	for b: int in scan.tiles.size():
		var landing: Vector2i = scan.landings[b]
		if not used_tiles.has(scan.tiles[b]) and not used.has(landing) and reach.is_reachable(landing) \
				and not _near_home_dock(map, landing):
			pool.append(b)
	rng.shuffle(pool)
	var want: int = rng.randi_range(MapRules.BEACH_CRATES_MIN, MapRules.BEACH_CRATES_MAX)
	var tiles: Array[Vector2i] = []
	for spacing: int in [SPACING, 1, 0]:
		for b: int in pool:
			if tiles.size() >= want:
				break
			var landing: Vector2i = scan.landings[b]
			if used.has(landing) or _too_close(tiles, scan.tiles[b], spacing):
				continue
			var crate := BeachCrateSite.new()
			crate.id = map.beach_crates.size()
			crate.tile = scan.tiles[b]
			crate.landing = landing
			map.beach_crates.append(crate)
			tiles.append(crate.tile)
			used[landing] = true


static func _place_fish(map: SeaMap, rng: SeededRandom, used: Dictionary, reach: DistanceField) -> void:
	var pool: Array[Vector2i] = []
	for y: int in range(1, map.height - 1):
		for x: int in range(1, map.width - 1):
			var c := Vector2i(x, y)
			if map.is_sailable(c) and reach.is_reachable(c) and not used.has(c) and not _near_home_dock(map, c):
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
