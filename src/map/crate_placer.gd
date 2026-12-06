class_name CratePlacer
extends RefCounted
## Places the 12 to 20 crate points: reachable sea tiles off every other site
## tile, spread at least SPACING apart where possible. Home waters are allowed.

const SPACING: int = 3


## Appends to map.crate_points. `loot` is every wreck, treasure access and
## harbour dock cell; `reach` is a distance field from any home dock (tiles it
## cannot reach are skipped). Crates keep MapRules.LOOT_DOCK_MIN_CHEBYSHEV from
## every home dock so the port's tap area never hides one.
static func place(map: SeaMap, rng: SeededRandom, loot: Array[Vector2i], reach: DistanceField) -> void:
	var used: Dictionary = {}
	for c: Vector2i in loot:
		used[c] = true
	for c: Vector2i in map.home_docks:
		used[c] = true
	var pool: Array[Vector2i] = []
	for y: int in range(1, map.height - 1):
		for x: int in range(1, map.width - 1):
			var c := Vector2i(x, y)
			if map.is_sailable(c) and reach.is_reachable(c) and not used.has(c) and not _near_home_dock(map, c):
				pool.append(c)
	rng.shuffle(pool)
	var want: int = rng.randi_range(MapRules.CRATE_POINTS_MIN, MapRules.CRATE_POINTS_MAX)
	for spacing: int in [SPACING, 1, 0]:
		for c: Vector2i in pool:
			if map.crate_points.size() >= want:
				return
			if not map.crate_points.has(c) and not _too_close(map, c, spacing):
				map.crate_points.append(c)


static func _too_close(map: SeaMap, c: Vector2i, spacing: int) -> bool:
	for other: Vector2i in map.crate_points:
		if maxi(absi(other.x - c.x), absi(other.y - c.y)) < spacing:
			return true
	return false


static func _near_home_dock(map: SeaMap, c: Vector2i) -> bool:
	for d: Vector2i in map.home_docks:
		if maxi(absi(d.x - c.x), absi(d.y - c.y)) < MapRules.LOOT_DOCK_MIN_CHEBYSHEV:
			return true
	return false
