extends GutTest
## SitePlacer is exercised through generated terrain: build it the way
## MapGenerator does, then place sites and check the results.


func _terrain(seed: int, captains: int) -> Array:
	var rng := SeededRandom.new(seed)
	var size: Vector2i = SeaMap.size_for(captains)
	var m: SeaMap = SeaMap.create(size.x, size.y)
	m.seed = seed
	m.captain_count = captains
	var blocked: PackedByteArray = HomePlacer.place(m, rng)
	IslandPlacer.place(m, rng, blocked)
	var fields: Array[DistanceField] = []
	for d: Vector2i in m.home_docks:
		fields.append(DistanceField.from(m, d))
	return [m, rng, fields]


func test_places_every_kind_of_site_and_balances_loot() -> void:
	var placed: int = 0
	for s: int in range(1, 21):
		var t: Array = _terrain(s, 4)
		var m: SeaMap = t[0]
		if not SitePlacer.place(m, t[1], t[2]):
			continue  # the generator retries these
		placed += 1
		assert_between(m.wrecks.size(), MapRules.WRECKS_MIN, MapRules.WRECKS_MAX)
		assert_between(m.crate_points.size(), MapRules.CRATE_POINTS_MIN, MapRules.CRATE_POINTS_MAX)
		assert_false(m.treasure_spots.is_empty())
		var means: Array[float] = MapFairness.loot_means(m, MapFairness.loot_sites(m))
		assert_lte(LootBalancer.ratio_of(means), MapRules.FAIRNESS_MAX_RATIO, "seed %d" % s)
	assert_gt(placed, 10, "most terrains accept sites on the first try")


func test_all_site_tiles_are_distinct() -> void:
	for s: int in range(1, 11):
		var t: Array = _terrain(s, 3)
		var m: SeaMap = t[0]
		if not SitePlacer.place(m, t[1], t[2]):
			continue
		var seen: Dictionary = {}
		var cells: Array[Vector2i] = []
		cells.append_array(m.home_docks)
		cells.append_array(m.crate_points)
		for w: WreckSite in m.wrecks:
			cells.append(w.tile)
		for sp: TreasureSite in m.treasure_spots:
			cells.append(sp.access)
		for isl: IslandSite in m.islands:
			if isl.harbour:
				cells.append(isl.dock)
		for c: Vector2i in cells:
			assert_false(seen.has(c), "seed %d: %s used twice" % [s, c])
			seen[c] = true


func test_fails_when_there_is_too_little_open_sea() -> void:
	var m: SeaMap = SeaMap.create(48, 30)
	m.captain_count = 3
	m.home_docks = [Vector2i(5, 5), Vector2i(42, 5), Vector2i(42, 24)]
	for y: int in 30:
		for x: int in 48:
			if x > 12 and x < 40:
				m.set_kind(Vector2i(x, y), TileKind.Kind.ROCK)
	var fields: Array[DistanceField] = []
	for d: Vector2i in m.home_docks:
		fields.append(DistanceField.from(m, d))
	assert_false(SitePlacer.place(m, SeededRandom.new(1), fields))


func test_placement_is_deterministic() -> void:
	var t1: Array = _terrain(5, 4)
	var t2: Array = _terrain(5, 4)
	var ok1: bool = SitePlacer.place(t1[0], t1[1], t1[2])
	var ok2: bool = SitePlacer.place(t2[0], t2[1], t2[2])
	assert_eq(ok1, ok2)
	assert_eq(StateHash.of(t1[0].to_dict()), StateHash.of(t2[0].to_dict()))
