extends GutTest


func _problems(m: SeaMap) -> Array[String]:
	return MapValidator.validate(m).problems


func _has(problems: Array[String], fragment: String) -> bool:
	for p: String in problems:
		if fragment in p:
			return true
	return false


func _assert_only(m: SeaMap, fragment: String) -> void:
	var p: Array[String] = _problems(m)
	assert_true(_has(p, fragment), "expected a problem containing '%s', got %s" % [fragment, p])
	assert_eq(p.size(), 1, "expected exactly one problem, got %s" % [p])


## One-row map, docks at both ends, a single wreck at x = wreck_x. Dock 0's
## mean distance is wreck_x, dock 1's is (length - 1 - wreck_x).
func _row_map(length: int, wreck_x: int) -> SeaMap:
	var m: SeaMap = SeaMap.create(length, 1)
	m.captain_count = 2
	m.home_docks = [Vector2i(0, 0), Vector2i(length - 1, 0)]
	var w := WreckSite.new()
	w.tile = Vector2i(wreck_x, 0)
	m.wrecks.append(w)
	return m


func test_full_size_symmetric_map_is_valid() -> void:
	var v: MapValidation = MapValidator.validate(ValidMapBuilder.build())
	assert_true(v.valid, str(v.problems))


func test_valid_map_reports_equal_fairness_means_per_dock() -> void:
	var v: MapValidation = MapValidator.validate(ValidMapBuilder.build())
	assert_eq(v.fairness_means.size(), 4)
	for mean: float in v.fairness_means:
		assert_almost_eq(mean, v.fairness_means[0], 0.0001)


func test_wrong_size_is_reported() -> void:
	var m: SeaMap = ValidMapBuilder.build()
	m.captain_count = 3
	m.home_docks.remove_at(3)
	assert_true(_has(_problems(m), "does not match 3 captains"))


func test_unsupported_captain_count_is_reported() -> void:
	var m: SeaMap = ValidMapBuilder.build()
	m.captain_count = 5
	assert_true(_has(_problems(m), "unsupported captain count 5"))


func test_home_dock_count_mismatch_is_reported() -> void:
	var m: SeaMap = ValidMapBuilder.build()
	m.home_docks.remove_at(3)
	assert_true(_has(_problems(m), "3 home docks for 4 captains"))


func test_home_dock_on_land_is_reported() -> void:
	var m: SeaMap = ValidMapBuilder.build()
	m.set_kind(m.home_docks[2], TileKind.Kind.ROCK)
	assert_true(_has(_problems(m), "home dock 2"))


func test_out_of_bounds_crate_point_is_reported_once() -> void:
	var m: SeaMap = ValidMapBuilder.build()
	m.crate_points[0] = Vector2i(-1, 5)
	_assert_only(m, "out of bounds")


func test_wreck_on_land_is_reported() -> void:
	var m: SeaMap = ValidMapBuilder.build()
	m.set_kind(m.wrecks[0].tile, TileKind.Kind.SAND)
	assert_true(_has(_problems(m), "wreck 0 tile"))


func test_treasure_tile_that_is_not_sand_is_reported() -> void:
	var m: SeaMap = ValidMapBuilder.build()
	m.set_kind(m.treasure_spots[1].tile, TileKind.Kind.GRASS)
	_assert_only(m, "treasure spot 1 tile")


func test_treasure_access_on_land_is_reported() -> void:
	var m: SeaMap = ValidMapBuilder.build()
	m.set_kind(m.treasure_spots[0].access, TileKind.Kind.SAND)
	assert_true(_has(_problems(m), "treasure spot 0 access tile"))


func test_island_tile_in_sea_is_reported() -> void:
	var m: SeaMap = ValidMapBuilder.build()
	m.set_kind(m.islands[2].tiles[0], TileKind.Kind.SEA)
	assert_true(_has(_problems(m), "island 2 tile"))


func test_harbour_dock_on_land_is_reported() -> void:
	var m: SeaMap = ValidMapBuilder.build()
	m.set_kind(m.islands[0].dock, TileKind.Kind.ROCK)
	assert_true(_has(_problems(m), "harbour island 0 dock"))


func test_walled_off_wreck_is_unreachable() -> void:
	var m: SeaMap = ValidMapBuilder.build()
	var w: Vector2i = m.wrecks[0].tile
	for dy: int in range(-1, 2):
		for dx: int in range(-1, 2):
			if dx != 0 or dy != 0:
				m.set_kind(w + Vector2i(dx, dy), TileKind.Kind.ROCK)
	assert_true(_has(_problems(m), "wreck 0 %s is not reachable" % w))


func test_walled_off_home_dock_is_unreachable() -> void:
	var m: SeaMap = ValidMapBuilder.build()
	var d: Vector2i = m.home_docks[1]
	for dy: int in range(-1, 2):
		for dx: int in range(-1, 2):
			if dx != 0 or dy != 0:
				m.set_kind(d + Vector2i(dx, dy), TileKind.Kind.ROCK)
	assert_true(_has(_problems(m), "home dock 1 %s is not reachable" % d))


func test_walled_off_crate_point_is_unreachable() -> void:
	var m: SeaMap = ValidMapBuilder.build()
	var c: Vector2i = m.crate_points[5]
	for dy: int in range(-1, 2):
		for dx: int in range(-1, 2):
			if dx != 0 or dy != 0:
				m.set_kind(c + Vector2i(dx, dy), TileKind.Kind.ROCK)
	assert_true(_has(_problems(m), "crate point %s is not reachable" % c))


func test_plain_island_enclosed_by_land_has_no_reachable_sea() -> void:
	var m: SeaMap = ValidMapBuilder.build()
	var isl: IslandSite = m.islands[2]
	# Plain island, id 2: ring its two tiles (14,15),(15,15) with rock, then
	# put the rock's own outside beyond the island's 8-neighbourhood.
	for y: int in range(13, 18):
		for x: int in range(12, 18):
			if m.get_kind(Vector2i(x, y)) == TileKind.Kind.SEA:
				m.set_kind(Vector2i(x, y), TileKind.Kind.ROCK)
	assert_true(isl.harbour == false)
	assert_true(_has(_problems(m), "island 2 has no reachable sea tile"))


func test_harbour_island_needs_reachable_dock_not_neighbour_sea() -> void:
	var m: SeaMap = ValidMapBuilder.build()
	var dock: Vector2i = m.islands[1].dock
	for dy: int in range(-1, 2):
		for dx: int in range(-1, 2):
			if dx != 0 or dy != 0:
				m.set_kind(dock + Vector2i(dx, dy), TileKind.Kind.ROCK)
	var p: Array[String] = _problems(m)
	assert_true(_has(p, "harbour island 1 dock"))
	assert_false(_has(p, "island 1 has no reachable"))


func test_too_few_wrecks_is_reported() -> void:
	var m: SeaMap = ValidMapBuilder.build()
	m.wrecks.resize(5)
	assert_true(_has(_problems(m), "5 wrecks, expected 6 to 10"))


func test_too_many_islands_is_reported() -> void:
	var m: SeaMap = ValidMapBuilder.build()
	for i: int in 5:
		var isl := IslandSite.new()
		isl.id = 100 + i
		m.islands.append(isl)
	assert_true(_has(_problems(m), "17 islands, expected 10 to 16"))


func test_too_few_harbour_islands_is_reported() -> void:
	var m: SeaMap = ValidMapBuilder.build()
	for i: int in 5:
		m.islands[i].harbour = false
	assert_true(_has(_problems(m), "harbour islands, expected 5 to 8"))


func test_too_few_crate_points_is_reported() -> void:
	var m: SeaMap = ValidMapBuilder.build()
	m.crate_points.resize(11)
	_assert_only(m, "11 crate points, expected 12 to 20")


func test_treasure_count_must_follow_map_pieces() -> void:
	var m: SeaMap = ValidMapBuilder.build()
	m.wrecks[7].map_piece = true
	m.wrecks[6].map_piece = true  # 5 pieces, 4 spots: needs 6 to 7
	_assert_only(m, "treasure spots")


func test_treasure_count_at_pieces_plus_two_is_allowed() -> void:
	var m: SeaMap = ValidMapBuilder.build()
	for w: WreckSite in m.wrecks:
		w.map_piece = false
	m.wrecks[0].map_piece = true
	m.wrecks[1].map_piece = true  # 2 pieces, 4 spots = pieces + 2
	assert_true(MapValidator.validate(m).valid)


func test_treasure_count_equal_to_pieces_is_reported() -> void:
	var m: SeaMap = ValidMapBuilder.build()
	m.wrecks[3].map_piece = true  # 4 pieces, 4 spots
	_assert_only(m, "treasure spots")


func test_duplicate_wreck_id_is_reported_once() -> void:
	var m: SeaMap = ValidMapBuilder.build()
	m.wrecks[1].id = m.wrecks[0].id
	m.wrecks[2].id = m.wrecks[0].id
	var n: int = 0
	for p: String in _problems(m):
		if "duplicate wreck id" in p:
			n += 1
	assert_eq(n, 1)


func test_duplicate_island_and_treasure_ids_are_reported() -> void:
	var m: SeaMap = ValidMapBuilder.build()
	m.islands[1].id = m.islands[0].id
	m.treasure_spots[1].id = m.treasure_spots[0].id
	var p: Array[String] = _problems(m)
	assert_true(_has(p, "duplicate island id"))
	assert_true(_has(p, "duplicate treasure spot id"))


func test_all_problems_are_collected_not_just_the_first() -> void:
	var m: SeaMap = ValidMapBuilder.build()
	m.crate_points.resize(11)
	m.wrecks.resize(5)
	m.captain_count = 5
	assert_gte(_problems(m).size(), 3)


func test_unfair_map_is_reported() -> void:
	var m: SeaMap = ValidMapBuilder.build()
	# Move dock 0's nearest wreck neighbours far away: take dock 0 to the middle.
	m.home_docks[0] = Vector2i(31, 19)
	assert_true(_has(_problems(m), "unfair"))


func test_fairness_ratio_exactly_at_limit_passes() -> void:
	# Means 200 and 230: ratio exactly 1.15.
	var v: MapValidation = MapValidator.validate(_row_map(431, 200))
	assert_almost_eq(v.fairness_means[0], 200.0, 0.001)
	assert_almost_eq(v.fairness_means[1], 230.0, 0.001)
	assert_false(_has(v.problems, "unfair"))


func test_fairness_ratio_just_over_limit_fails() -> void:
	# Means 200 and 231: ratio 1.155.
	assert_true(_has(_problems(_row_map(432, 200)), "unfair"))


func test_fewer_than_six_loot_sites_uses_all_of_them() -> void:
	var v: MapValidation = MapValidator.validate(_row_map(41, 20))
	assert_eq(v.fairness_means.size(), 2)
	assert_almost_eq(v.fairness_means[0], 20.0, 0.001)
	assert_almost_eq(v.fairness_means[1], 20.0, 0.001)


func test_only_nearest_six_loot_sites_count() -> void:
	var m: SeaMap = SeaMap.create(100, 1)
	m.captain_count = 2
	m.home_docks = [Vector2i(0, 0), Vector2i(99, 0)]
	for x: int in [1, 2, 3, 4, 5, 6, 90]:
		var w := WreckSite.new()
		w.id = x
		w.tile = Vector2i(x, 0)
		m.wrecks.append(w)
	var v: MapValidation = MapValidator.validate(m)
	assert_almost_eq(v.fairness_means[0], 3.5, 0.001)  # 1..6, not 90


func test_dock_reaching_no_loot_is_reported() -> void:
	var m: SeaMap = _row_map(21, 5)
	m.set_kind(Vector2i(10, 0), TileKind.Kind.ROCK)
	var p: Array[String] = _problems(m)
	assert_true(_has(p, "home dock 1 cannot reach any loot site"))
	assert_true(_has(p, "home dock 1 (20, 0) is not reachable"))


func test_no_loot_sites_gives_no_fairness_means() -> void:
	var m: SeaMap = _row_map(21, 5)
	m.wrecks.clear()
	assert_true(MapValidator.validate(m).fairness_means.is_empty())


func test_harbour_docks_and_treasure_access_count_as_loot() -> void:
	var m: SeaMap = SeaMap.create(30, 1)
	m.captain_count = 2
	m.home_docks = [Vector2i(0, 0), Vector2i(29, 0)]
	var isl := IslandSite.new()
	isl.harbour = true
	isl.dock = Vector2i(10, 0)
	m.islands.append(isl)
	var t := TreasureSite.new()
	t.access = Vector2i(20, 0)
	m.treasure_spots.append(t)
	var v: MapValidation = MapValidator.validate(m)
	assert_almost_eq(v.fairness_means[0], 15.0, 0.001)
	assert_almost_eq(v.fairness_means[1], 14.0, 0.001)  # (19 + 9) / 2


func test_validate_runs_fast_enough_on_full_map() -> void:
	var m: SeaMap = ValidMapBuilder.build()
	var start: int = Time.get_ticks_msec()
	for i: int in 20:
		MapValidator.validate(m)
	var per_call: float = (Time.get_ticks_msec() - start) / 20.0
	gut.p("validate() on 64x40: %.1f ms per call" % per_call)
	assert_lt(per_call, 100.0)
