extends GutTest


func _setup() -> Array:
	var m: SeaMap = SeaMap.create(48, 30)
	m.captain_count = 3
	m.home_docks = [Vector2i(5, 5), Vector2i(42, 5), Vector2i(42, 24)]
	for x: int in range(10, 20):  # a short rock wall
		m.set_kind(Vector2i(x, 15), TileKind.Kind.ROCK)
	return [m, DistanceField.from(m, m.home_docks[0])]


func test_places_between_12_and_20_distinct_reachable_sea_tiles() -> void:
	for s: int in 10:
		var t: Array = _setup()
		var m: SeaMap = t[0]
		CratePlacer.place(m, SeededRandom.new(s), [] as Array[Vector2i], t[1])
		assert_between(m.crate_points.size(), MapRules.CRATE_POINTS_MIN, MapRules.CRATE_POINTS_MAX)
		var seen: Dictionary = {}
		for c: Vector2i in m.crate_points:
			assert_true(m.is_sailable(c))
			assert_false(seen.has(c))
			seen[c] = true


func test_avoids_loot_and_home_docks() -> void:
	var t: Array = _setup()
	var m: SeaMap = t[0]
	var loot: Array[Vector2i] = []
	for x: int in 48:
		for y: int in range(1, 29):
			if (x + y) % 2 == 0 and not (x in range(10, 20) and y == 15):
				loot.append(Vector2i(x, y))
	CratePlacer.place(m, SeededRandom.new(1), loot, t[1])
	for c: Vector2i in m.crate_points:
		assert_false(loot.has(c))
		assert_false(m.home_docks.has(c))


func test_keeps_spacing_when_there_is_room() -> void:
	var t: Array = _setup()
	var m: SeaMap = t[0]
	CratePlacer.place(m, SeededRandom.new(2), [] as Array[Vector2i], t[1])
	for i: int in m.crate_points.size():
		for j: int in range(i + 1, m.crate_points.size()):
			var d: Vector2i = (m.crate_points[i] - m.crate_points[j]).abs()
			assert_gte(maxi(d.x, d.y), CratePlacer.SPACING)


func test_skips_tiles_the_reference_dock_cannot_reach() -> void:
	var m: SeaMap = SeaMap.create(48, 30)
	m.captain_count = 3
	m.home_docks = [Vector2i(5, 5), Vector2i(42, 5), Vector2i(42, 24)]
	for y: int in 30:
		m.set_kind(Vector2i(24, y), TileKind.Kind.ROCK)  # splits the sea in two
	CratePlacer.place(m, SeededRandom.new(3), [] as Array[Vector2i], DistanceField.from(m, m.home_docks[0]))
	for c: Vector2i in m.crate_points:
		assert_lt(c.x, 24)


func test_is_deterministic() -> void:
	var a: Array = _setup()
	var b: Array = _setup()
	CratePlacer.place(a[0], SeededRandom.new(4), [] as Array[Vector2i], a[1])
	CratePlacer.place(b[0], SeededRandom.new(4), [] as Array[Vector2i], b[1])
	assert_eq(a[0].crate_points, b[0].crate_points)


func test_keeps_loot_dock_distance_from_home_docks() -> void:
	for s: int in 20:
		var t: Array = _setup()
		var m: SeaMap = t[0]
		CratePlacer.place(m, SeededRandom.new(s), [] as Array[Vector2i], t[1])
		for c: Vector2i in m.crate_points:
			for d: Vector2i in m.home_docks:
				assert_gte(maxi(absi(c.x - d.x), absi(c.y - d.y)), MapRules.LOOT_DOCK_MIN_CHEBYSHEV)
