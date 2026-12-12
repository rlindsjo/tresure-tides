extends GutTest

const NO_TILES: Array[Vector2i] = []


## 48x30 sea with a short rock wall and two sand islands (6 x 3 tiles each)
## whose edges give plenty of beaches.
func _setup() -> Array:
	var m: SeaMap = SeaMap.create(48, 30)
	m.captain_count = 3
	m.home_docks = [Vector2i(5, 5), Vector2i(42, 5), Vector2i(42, 24)]
	for x: int in range(10, 20):  # a short rock wall
		m.set_kind(Vector2i(x, 15), TileKind.Kind.ROCK)
	for origin: Vector2i in [Vector2i(14, 5), Vector2i(26, 18)]:
		var isl := IslandSite.new()
		isl.id = m.islands.size()
		for dy: int in 3:
			for dx: int in 6:
				var c: Vector2i = origin + Vector2i(dx, dy)
				m.set_kind(c, TileKind.Kind.SAND)
				isl.tiles.append(c)
		m.islands.append(isl)
	var reach: DistanceField = DistanceField.from(m, m.home_docks[0])
	return [m, reach, _scan(m)]


## Every beach with the stop cells that are open (no reachability filter).
func _scan(m: SeaMap) -> BeachScan:
	var open: Dictionary = {}
	for y: int in range(1, m.height - 1):
		for x: int in range(1, m.width - 1):
			if Passability.is_open(m, Vector2i(x, y)):
				open[Vector2i(x, y)] = true
	return BeachScan.scan(m, open)


## A 48x30 sea with one 9x9 island (sand shore, grass inside) at (20,10) and a
## sand "home island" at (3,20) that is not in map.islands.
func _big_island() -> Array:
	var m: SeaMap = SeaMap.create(48, 30)
	m.captain_count = 3
	m.home_docks = [Vector2i(5, 5), Vector2i(42, 5), Vector2i(42, 24)]
	var isl := IslandSite.new()
	for dy: int in 9:
		for dx: int in 9:
			var c := Vector2i(20 + dx, 10 + dy)
			var edge: bool = dx == 0 or dy == 0 or dx == 8 or dy == 8
			m.set_kind(c, TileKind.Kind.SAND if edge else TileKind.Kind.GRASS)
			isl.tiles.append(c)
	m.islands.append(isl)
	for dx: int in 4:
		m.set_kind(Vector2i(3 + dx, 20), TileKind.Kind.SAND)
	var reach: DistanceField = DistanceField.from(m, m.home_docks[0])
	return [m, reach, _scan(m)]


func _place(t: Array, s: int, loot: Array[Vector2i] = [], used: Array[Vector2i] = NO_TILES) -> void:
	CratePlacer.place(t[0], SeededRandom.new(s), loot, used, t[2], t[1])


func test_places_beach_crates_on_land_with_an_open_stop_cell_and_a_boat_path() -> void:
	for s: int in 10:
		var t: Array = _setup()
		var m: SeaMap = t[0]
		_place(t, s)
		assert_between(m.beach_crates.size(), MapRules.BEACH_CRATES_MIN, MapRules.BEACH_CRATES_MAX)
		for i: int in m.beach_crates.size():
			var b: BeachCrateSite = m.beach_crates[i]
			assert_eq(b.id, i)
			assert_eq(m.get_kind(b.tile), TileKind.Kind.SAND)
			assert_eq(m.get_kind(b.beach), TileKind.Kind.SAND)
			assert_true(Passability.is_open(m, b.landing))
			assert_between(b.boat_tiles, 1, MapRules.MAX_BOAT_TILES)
			assert_eq(b.boat_tiles, BoatPath.tiles(m, b.landing, b.beach))
			assert_eq(b.walk_tiles, LandPath.walk_tiles(m, b.beach, b.tile))


func test_wood_crate_may_lie_up_to_crate_max_walk_inland() -> void:
	var max_walk: int = 0
	var on_grass: int = 0
	for s: int in 20:
		var t: Array = _big_island()
		var m: SeaMap = t[0]
		_place(t, s)
		for b: BeachCrateSite in m.beach_crates:
			assert_lte(b.walk_tiles, MapRules.CRATE_MAX_WALK, "seed %d" % s)
			max_walk = maxi(max_walk, b.walk_tiles)
			if m.get_kind(b.tile) == TileKind.Kind.GRASS:
				on_grass += 1
				assert_gt(b.walk_tiles, 0, "grass is inland")
	assert_eq(max_walk, MapRules.CRATE_MAX_WALK, "crates do reach the full walk")
	assert_gt(on_grass, 0)


func test_wood_never_on_a_home_island() -> void:
	for s: int in 20:
		var t: Array = _big_island()
		var m: SeaMap = t[0]
		_place(t, s)
		for b: BeachCrateSite in m.beach_crates:
			assert_false(b.tile.y == 20 and b.tile.x >= 3 and b.tile.x < 7, "seed %d crate %s on the home island" % [s, b.tile])
			assert_false(b.beach.y == 20 and b.beach.x >= 3 and b.beach.x < 7)


func test_places_fish_points_on_distinct_reachable_sea_tiles() -> void:
	for s: int in 10:
		var t: Array = _setup()
		var m: SeaMap = t[0]
		_place(t, s)
		assert_between(m.crate_points.size(), MapRules.FISH_POINTS_MIN, MapRules.FISH_POINTS_MAX)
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
			if (x + y) % 2 == 0 and m.is_sailable(Vector2i(x, y)):
				loot.append(Vector2i(x, y))
	_place(t, 1, loot)
	for c: Vector2i in m.crate_points:
		assert_false(loot.has(c))
		assert_false(m.home_docks.has(c))
	for b: BeachCrateSite in m.beach_crates:
		assert_false(loot.has(b.landing))


func test_beach_crates_skip_tiles_used_by_wrecks_and_treasure() -> void:
	var t: Array = _setup()
	var m: SeaMap = t[0]
	var used: Array[Vector2i] = []
	for i: int in 12:
		used.append((t[2] as BeachScan).tiles[i])
	_place(t, 3, [], used)
	for b: BeachCrateSite in m.beach_crates:
		assert_false(used.has(b.tile))


func test_landings_are_distinct_from_each_other_and_from_fish() -> void:
	for s: int in 10:
		var t: Array = _setup()
		var m: SeaMap = t[0]
		_place(t, s)
		var seen: Dictionary = {}
		for b: BeachCrateSite in m.beach_crates:
			assert_false(seen.has(b.landing), "landing %s shared" % b.landing)
			seen[b.landing] = true
		for c: Vector2i in m.crate_points:
			assert_false(seen.has(c), "fish %s on a landing" % c)
			seen[c] = true


func test_keeps_spacing_when_there_is_room() -> void:
	var t: Array = _setup()
	var m: SeaMap = t[0]
	_place(t, 2)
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
	var isl := IslandSite.new()  # a beach on the far side
	for x: int in range(30, 40):
		isl.tiles.append(Vector2i(x, 10))
		m.set_kind(Vector2i(x, 10), TileKind.Kind.SAND)
	m.islands.append(isl)
	CratePlacer.place(m, SeededRandom.new(3), [] as Array[Vector2i], NO_TILES, _scan(m),
			DistanceField.from(m, m.home_docks[0]))
	for c: Vector2i in m.crate_points:
		assert_lt(c.x, 24)
	assert_eq(m.beach_crates.size(), 0, "no beach on the reachable side")


func test_is_deterministic() -> void:
	var a: Array = _setup()
	var b: Array = _setup()
	_place(a, 4)
	_place(b, 4)
	assert_eq(StateHash.of(a[0].to_dict()), StateHash.of(b[0].to_dict()))


func test_keeps_loot_dock_distance_from_home_docks() -> void:
	for s: int in 20:
		var t: Array = _setup()
		var m: SeaMap = t[0]
		_place(t, s)
		var cells: Array[Vector2i] = m.crate_points.duplicate()
		for b: BeachCrateSite in m.beach_crates:
			cells.append(b.landing)
		for c: Vector2i in cells:
			for d: Vector2i in m.home_docks:
				assert_gte(maxi(absi(c.x - d.x), absi(c.y - d.y)), MapRules.LOOT_DOCK_MIN_CHEBYSHEV)
