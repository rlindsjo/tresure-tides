extends GutTest


func _expected_mean(map: SeaMap, loot: Array[Vector2i], dock: Vector2i) -> float:
	var f: DistanceField = DistanceField.from(map, dock)
	var d: Array[float] = []
	for c: Vector2i in loot:
		if f.is_reachable(c):
			d.append(f.distance_to(c))
	if d.is_empty():
		return INF
	d.sort()
	var n: int = mini(6, d.size())
	var total: float = 0.0
	for i: int in n:
		total += d[i]
	return total / n


func _map_with(rows: Array[String], docks: Array[Vector2i], loot: Array[Vector2i]) -> SeaMap:
	var m: SeaMap = MapFixtures.from_rows(rows)
	assert_not_null(m)
	m.captain_count = docks.size()
	m.home_docks = docks
	for i: int in loot.size():
		var w := WreckSite.new()
		w.id = i
		w.landing = loot[i]
		m.wrecks.append(w)
	return m


func _assert_matches_full(m: SeaMap) -> void:
	var loot: Array[Vector2i] = MapFairness.loot_sites(m)
	var means: Array[float] = MapFairness.loot_means(m, loot)
	assert_eq(means.size(), m.home_docks.size())
	for i: int in means.size():
		assert_eq(means[i], _expected_mean(m, loot, m.home_docks[i]), "dock %d" % i)


func test_loot_means_match_full_fields_on_asymmetric_map() -> void:
	var rows: Array[String] = [
		"..........",
		".##...#...",
		"....#.#...",
		".r..#.....",
		"..........",
		"...##.....",
	]
	var loot: Array[Vector2i] = [Vector2i(9, 0), Vector2i(1, 2), Vector2i(9, 5), Vector2i(5, 4),
			Vector2i(0, 5), Vector2i(8, 3), Vector2i(3, 2), Vector2i(7, 1)]
	_assert_matches_full(_map_with(rows, [Vector2i(0, 0), Vector2i(9, 3), Vector2i(2, 5)], loot))


func test_loot_means_match_with_distance_ties() -> void:
	var rows: Array[String] = ["...........", "...........", "..........."]
	# Symmetric about the dock at x=5: pairs at equal distance, more than 6 sites.
	var loot: Array[Vector2i] = [Vector2i(3, 1), Vector2i(7, 1), Vector2i(2, 1), Vector2i(8, 1),
			Vector2i(1, 1), Vector2i(9, 1), Vector2i(0, 1), Vector2i(10, 1)]
	_assert_matches_full(_map_with(rows, [Vector2i(5, 1), Vector2i(0, 0), Vector2i(10, 2)], loot))


func test_loot_means_match_with_an_unreachable_site() -> void:
	var rows: Array[String] = ["....#....", "....#....", "....#...."]
	var loot: Array[Vector2i] = [Vector2i(1, 0), Vector2i(2, 1), Vector2i(3, 2), Vector2i(0, 2),
			Vector2i(1, 2), Vector2i(2, 0), Vector2i(3, 0), Vector2i(7, 1)]
	_assert_matches_full(_map_with(rows, [Vector2i(0, 0), Vector2i(8, 0)], loot))


func test_dock_walled_from_all_loot_has_infinite_mean() -> void:
	var m: SeaMap = _map_with(["..#.."], [Vector2i(0, 0)], [Vector2i(4, 0)])
	assert_eq(MapFairness.loot_means(m, MapFairness.loot_sites(m))[0], INF)


func test_loot_sites_lists_wrecks_then_access_then_harbour_docks() -> void:
	var m: SeaMap = _map_with(["......"], [Vector2i(0, 0)], [Vector2i(1, 0)])
	var t := TreasureSite.new()
	t.access = Vector2i(2, 0)
	m.treasure_spots.append(t)
	var isl := IslandSite.new()
	isl.harbour = true
	isl.dock = Vector2i(3, 0)
	m.islands.append(isl)
	var plain := IslandSite.new()
	plain.dock = Vector2i(4, 0)
	m.islands.append(plain)
	assert_eq(MapFairness.loot_sites(m), [Vector2i(1, 0), Vector2i(2, 0), Vector2i(3, 0)] as Array[Vector2i])


func test_fairness_measures_wreck_landing_not_the_sand_tile() -> void:
	var m: SeaMap = _map_with(["....#"], [Vector2i(0, 0)], [Vector2i(3, 0)])
	m.wrecks[0].tile = Vector2i(4, 0)  # the beach tile, one step farther
	var loot: Array[Vector2i] = MapFairness.loot_sites(m)
	assert_eq(loot, [Vector2i(3, 0)] as Array[Vector2i])
	assert_eq(MapFairness.loot_means(m, loot)[0], 3.0)


func test_loot_sites_skips_land_cells() -> void:
	var m: SeaMap = _map_with(["..#"], [Vector2i(0, 0)], [Vector2i(2, 0)])
	assert_true(MapFairness.loot_sites(m).is_empty())


func test_problems_empty_for_equal_means() -> void:
	assert_true(MapFairness.problems([10.0, 10.0, 10.0] as Array[float]).is_empty())


func test_problems_reports_infinite_dock_and_ignores_it_in_ratio() -> void:
	var p: Array[String] = MapFairness.problems([10.0, INF, 11.0] as Array[float])
	assert_eq(p.size(), 1)
	assert_true("home dock 1 cannot reach any loot site" in p[0])


func test_problems_ratio_at_limit_passes_and_just_over_fails() -> void:
	assert_true(MapFairness.problems([200.0, 230.0] as Array[float]).is_empty())
	assert_eq(MapFairness.problems([200.0, 231.0] as Array[float]).size(), 1)
