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
	w.landing = w.tile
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


func test_crate_point_beside_a_home_dock_is_reported() -> void:
	var m: SeaMap = ValidMapBuilder.build()
	var dock: Vector2i = m.home_docks[1]
	var spot: Vector2i = dock + Vector2i(0, 1)
	if not m.is_sailable(spot):
		spot = dock + Vector2i(0, -1)
	m.crate_points[0] = spot
	assert_true(_has(_problems(m), "fish point"))


func test_out_of_bounds_fish_point_is_reported_once() -> void:
	var m: SeaMap = ValidMapBuilder.build()
	m.crate_points[0] = Vector2i(-1, 5)
	_assert_only(m, "out of bounds")


func test_wreck_landing_on_land_is_reported() -> void:
	var m: SeaMap = ValidMapBuilder.build()
	m.set_kind(m.wrecks[0].landing, TileKind.Kind.SAND)
	assert_true(_has(_problems(m), "wreck 0 landing"))


func test_wreck_tile_that_is_not_sand_is_reported() -> void:
	var m: SeaMap = ValidMapBuilder.build()
	m.set_kind(m.wrecks[0].tile, TileKind.Kind.GRASS)
	assert_true(_has(_problems(m), "wreck 0 tile %s is not sand" % [m.wrecks[0].tile]))


func test_wreck_with_wrong_boat_tiles_is_reported() -> void:
	var m: SeaMap = ValidMapBuilder.build()
	m.wrecks[0].boat_tiles = 2
	_assert_only(m, "wreck 0 boat_tiles is 2 but the boat path is 1")


func test_wreck_stop_cell_two_boat_steps_away_needs_boat_tiles_two() -> void:
	var m: SeaMap = ValidMapBuilder.build()
	m.wrecks[0].landing += Vector2i(0, -1)  # (6,8): still open, one step further
	m.wrecks[0].boat_tiles = 2
	assert_true(MapValidator.validate(m).valid, str(_problems(m)))


func test_boat_tiles_zero_or_over_the_max_is_reported() -> void:
	var m: SeaMap = ValidMapBuilder.build()
	m.wrecks[0].boat_tiles = 0
	assert_true(_has(_problems(m), "wreck 0 boat_tiles is 0, expected 1 to 4"))
	m = ValidMapBuilder.build()
	m.beach_crates[0].boat_tiles = MapRules.MAX_BOAT_TILES + 1
	assert_true(_has(_problems(m), "beach crate 0 boat_tiles is 5, expected 1 to 4"))
	m = ValidMapBuilder.build()
	m.treasure_spots[0].boat_tiles = 0
	assert_true(_has(_problems(m), "treasure spot 0 boat_tiles is 0, expected 1 to 4"))


func test_stop_cell_beside_land_is_not_open_and_is_reported() -> void:
	var m: SeaMap = ValidMapBuilder.build()
	m.wrecks[0].landing = m.wrecks[0].tile + Vector2i(0, -1)  # the shore cell itself
	m.wrecks[0].boat_tiles = 0
	assert_true(_has(_problems(m), "wreck 0 landing %s is not an open stop cell" % [m.wrecks[0].landing]))


func test_stop_cell_on_a_dock_is_reported() -> void:
	var m: SeaMap = ValidMapBuilder.build()
	m.wrecks[0].landing = m.islands[0].dock
	assert_true(_has(_problems(m), "is not an open stop cell"))


func test_stop_cell_in_home_waters_is_reported() -> void:
	var m: SeaMap = ValidMapBuilder.build()
	m.beach_crates[0].landing = m.home_docks[0] + Vector2i(3, 0)
	assert_true(_has(_problems(m), "inside the home waters of dock"))


func test_stop_cell_with_a_wrong_boat_tiles_count_is_reported() -> void:
	var m: SeaMap = ValidMapBuilder.build()
	m.wrecks[0].landing = Vector2i(10, 10)  # open sea on another side of the island, no boat path of any size match
	m.wrecks[0].boat_tiles = 1
	assert_true(_has(_problems(m), "wreck 0 boat_tiles is 1 but the boat path is"))


func test_treasure_tile_that_is_not_sand_or_grass_is_reported() -> void:
	var m: SeaMap = ValidMapBuilder.build()
	m.set_kind(m.treasure_spots[1].tile, TileKind.Kind.ROCK)
	assert_true(_has(_problems(m), "treasure spot 1 tile %s is not sand or grass" % [m.treasure_spots[1].tile]))


func test_inland_grass_treasure_is_valid() -> void:
	var m: SeaMap = ValidMapBuilder.build()
	assert_eq(m.get_kind(m.treasure_spots[0].tile), TileKind.Kind.GRASS)
	assert_true(MapValidator.validate(m).valid)


func test_treasure_beach_that_is_not_sand_is_reported() -> void:
	var m: SeaMap = ValidMapBuilder.build()
	m.set_kind(m.treasure_spots[0].beach, TileKind.Kind.GRASS)
	assert_true(_has(_problems(m), "treasure spot 0 beach %s is not sand" % [m.treasure_spots[0].beach]))


func test_treasure_with_wrong_boat_tiles_is_reported() -> void:
	var m: SeaMap = ValidMapBuilder.build()
	m.treasure_spots[0].boat_tiles = 3
	assert_true(_has(_problems(m), "treasure spot 0 boat_tiles is 3 but the boat path is 1"))


func test_treasure_walk_tiles_that_differ_from_the_land_path_are_reported() -> void:
	var m: SeaMap = ValidMapBuilder.build()
	m.treasure_spots[0].walk_tiles = 5
	_assert_only(m, "treasure spot 0 walk_tiles is 5 but the land path is 2")


func test_treasure_unreachable_by_land_is_reported() -> void:
	var m: SeaMap = ValidMapBuilder.build()
	m.treasure_spots[0].tile = m.islands[0].tiles[0]  # another island's sand
	assert_true(_has(_problems(m), "treasure spot 0 tile %s cannot be walked to" % [m.islands[0].tiles[0]]))


func test_treasure_farther_inland_than_the_max_walk_is_reported() -> void:
	var m: SeaMap = ValidMapBuilder.build()
	var beach_island: IslandSite = m.islands[12]
	for y: int in range(6, 13):  # a grass strip south of the treasure, (30,6)..(30,12)
		var c := Vector2i(30, y)
		m.set_kind(c, TileKind.Kind.GRASS)
		beach_island.tiles.append(c)
	var spot: TreasureSite = m.treasure_spots[0]
	spot.tile = Vector2i(30, 12)
	spot.walk_tiles = 9
	var p: Array[String] = _problems(m)
	assert_true(_has(p, "treasure spot 0 is 9 steps inland, at most 8 allowed"))
	assert_false(_has(p, "walk_tiles"))


func test_treasure_exactly_at_the_max_walk_is_valid() -> void:
	var m: SeaMap = ValidMapBuilder.build()
	var beach_island: IslandSite = m.islands[12]
	for y: int in range(6, 12):
		var c := Vector2i(30, y)
		m.set_kind(c, TileKind.Kind.GRASS)
		beach_island.tiles.append(c)
	var spot: TreasureSite = m.treasure_spots[0]
	spot.tile = Vector2i(30, 11)
	spot.walk_tiles = MapRules.TREASURE_MAX_WALK
	assert_true(MapValidator.validate(m).valid, str(_problems(m)))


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
	var w: Vector2i = m.wrecks[0].landing
	for dy: int in range(-1, 2):
		for dx: int in range(-1, 2):
			if dx != 0 or dy != 0:
				m.set_kind(w + Vector2i(dx, dy), TileKind.Kind.ROCK)
	assert_true(_has(_problems(m), "wreck 0 landing %s is not reachable" % w))


func test_walled_off_home_dock_is_unreachable() -> void:
	var m: SeaMap = ValidMapBuilder.build()
	var d: Vector2i = m.home_docks[1]
	for dy: int in range(-1, 2):
		for dx: int in range(-1, 2):
			if dx != 0 or dy != 0:
				m.set_kind(d + Vector2i(dx, dy), TileKind.Kind.ROCK)
	assert_true(_has(_problems(m), "home dock 1 %s is not reachable" % d))


func test_walled_off_fish_point_is_unreachable() -> void:
	var m: SeaMap = ValidMapBuilder.build()
	var c: Vector2i = m.crate_points[5]
	for dy: int in range(-1, 2):
		for dx: int in range(-1, 2):
			if dx != 0 or dy != 0:
				m.set_kind(c + Vector2i(dx, dy), TileKind.Kind.ROCK)
	assert_true(_has(_problems(m), "fish point 5 %s is not reachable" % c))


func test_walled_off_beach_crate_landing_is_unreachable() -> void:
	var m: SeaMap = ValidMapBuilder.build()
	var c: Vector2i = m.beach_crates[3].landing
	for dy: int in range(-1, 2):
		for dx: int in range(-1, 2):
			var n: Vector2i = c + Vector2i(dx, dy)
			if (dx != 0 or dy != 0) and n != m.beach_crates[3].tile:
				m.set_kind(n, TileKind.Kind.ROCK)
	assert_true(_has(_problems(m), "beach crate 3 landing %s is not reachable" % c))


func test_island_with_no_legal_stop_cell_is_reported() -> void:
	var m: SeaMap = ValidMapBuilder.build()
	var isl: IslandSite = m.islands[2]
	# Plain island, id 2: ring its two tiles (14,15),(15,15) with rock, then
	# put the rock's own outside beyond the island's 8-neighbourhood.
	for y: int in range(13, 18):
		for x: int in range(12, 18):
			if m.get_kind(Vector2i(x, y)) == TileKind.Kind.SEA:
				m.set_kind(Vector2i(x, y), TileKind.Kind.ROCK)
	assert_true(isl.harbour == false)
	assert_true(_has(_problems(m), "island 2 has no legal stop cell"))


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
	var isl := IslandSite.new()
	isl.id = 100
	m.islands.append(isl)
	assert_true(_has(_problems(m), "17 islands, expected 10 to 16"))


func test_too_few_harbour_islands_is_reported() -> void:
	var m: SeaMap = ValidMapBuilder.build()
	for i: int in 5:
		m.islands[i].harbour = false
	assert_true(_has(_problems(m), "harbour islands, expected 5 to 8"))


func test_too_few_fish_points_is_reported() -> void:
	var m: SeaMap = ValidMapBuilder.build()
	m.crate_points.resize(5)
	_assert_only(m, "5 fish points, expected 6 to 10")


func test_too_many_fish_points_is_reported() -> void:
	var m: SeaMap = ValidMapBuilder.build()
	for x: int in range(30, 33):  # three more reachable sea cells, 11 in all
		m.crate_points.append(Vector2i(x, 30))
	assert_true(_has(_problems(m), "11 fish points, expected 6 to 10"))


func test_too_few_beach_crates_is_reported() -> void:
	var m: SeaMap = ValidMapBuilder.build()
	m.beach_crates.resize(7)
	_assert_only(m, "7 beach crates, expected 8 to 12")


func test_too_many_beach_crates_is_reported() -> void:
	var m: SeaMap = ValidMapBuilder.build()
	for i: int in 5:
		var b := BeachCrateSite.new()
		b.id = 100 + i
		b.tile = m.beach_crates[0].tile
		b.landing = m.beach_crates[0].landing
		m.beach_crates.append(b)
	assert_true(_has(_problems(m), "13 beach crates, expected 8 to 12"))


func test_beach_crate_landing_on_land_is_reported() -> void:
	var m: SeaMap = ValidMapBuilder.build()
	m.set_kind(m.beach_crates[0].landing, TileKind.Kind.SAND)
	assert_true(_has(_problems(m), "beach crate 0 landing"))


func test_beach_crate_tile_that_is_not_sand_or_grass_is_reported() -> void:
	var m: SeaMap = ValidMapBuilder.build()
	m.set_kind(m.beach_crates[0].tile, TileKind.Kind.ROCK)
	assert_true(_has(_problems(m), "beach crate 0 tile %s is not sand or grass" % [m.beach_crates[0].tile]))


func test_beach_crate_beach_that_is_not_sand_is_reported() -> void:
	var m: SeaMap = ValidMapBuilder.build()
	m.set_kind(m.beach_crates[0].beach, TileKind.Kind.GRASS)
	assert_true(_has(_problems(m), "beach crate 0 beach %s is not sand" % [m.beach_crates[0].beach]))


func test_beach_crate_inland_on_grass_is_valid_with_its_walk() -> void:
	var m: SeaMap = ValidMapBuilder.build()
	var c: BeachCrateSite = m.beach_crates[0]  # tile (16,3), a lone sand tile
	var inland: Array[Vector2i] = [Vector2i(16, 4), Vector2i(16, 5)]
	for t: Vector2i in inland:
		m.set_kind(t, TileKind.Kind.GRASS)
		m.islands[12].tiles.append(t)
	c.tile = inland[1]
	c.beach = Vector2i(16, 3)
	c.walk_tiles = 2
	assert_true(MapValidator.validate(m).valid, str(_problems(m)))


func test_beach_crate_walk_tiles_that_differ_from_the_land_path_are_reported() -> void:
	var m: SeaMap = ValidMapBuilder.build()
	m.beach_crates[0].walk_tiles = 2
	assert_true(_has(_problems(m), "beach crate 0 walk_tiles is 2 but the land path is 0"))


func test_beach_crate_farther_inland_than_the_crate_max_walk_is_reported() -> void:
	var m: SeaMap = ValidMapBuilder.build()
	var c: BeachCrateSite = m.beach_crates[0]
	var column: Array[Vector2i] = []
	for dy: int in range(1, MapRules.CRATE_MAX_WALK + 2):
		column.append(c.beach + Vector2i(0, dy))
	for t: Vector2i in column:
		m.set_kind(t, TileKind.Kind.GRASS)
		m.islands[12].tiles.append(t)
	c.tile = column[column.size() - 1]
	c.walk_tiles = column.size()
	var p: Array[String] = _problems(m)
	assert_true(_has(p, "beach crate 0 is 4 steps inland, at most 3 allowed"))
	assert_false(_has(p, "walk_tiles"))


func test_beach_crate_on_a_home_island_is_reported() -> void:
	var m: SeaMap = ValidMapBuilder.build()
	var tile: Vector2i = m.beach_crates[0].tile + Vector2i(1, 0)
	m.set_kind(tile, TileKind.Kind.SAND)  # sand that belongs to no listed island
	m.beach_crates[0].tile = tile
	m.beach_crates[0].landing = tile + Vector2i(0, -1)
	assert_true(_has(_problems(m), "beach crate 0 tile %s is not on an island" % [tile]))


func test_beach_crate_with_wrong_boat_tiles_is_reported() -> void:
	var m: SeaMap = ValidMapBuilder.build()
	m.beach_crates[0].boat_tiles = 2
	assert_true(_has(_problems(m), "beach crate 0 boat_tiles is 2 but the boat path is 1"))


func test_duplicate_beach_crate_ids_are_reported() -> void:
	var m: SeaMap = ValidMapBuilder.build()
	m.beach_crates[1].id = m.beach_crates[0].id
	assert_true(_has(_problems(m), "duplicate beach crate id 0"))


func test_two_beach_crates_on_one_tile_are_reported() -> void:
	var m: SeaMap = ValidMapBuilder.build()
	m.beach_crates[1].tile = m.beach_crates[0].tile
	assert_true(_has(_problems(m), "beach crate 0 tile and beach crate 1 tile share tile"))


func test_beach_crate_on_a_wreck_tile_is_reported() -> void:
	var m: SeaMap = ValidMapBuilder.build()
	m.beach_crates[0].tile = m.wrecks[0].tile
	assert_true(_has(_problems(m), "share tile"))


func test_treasure_tile_on_a_wreck_tile_is_reported() -> void:
	var m: SeaMap = ValidMapBuilder.build()
	m.treasure_spots[0].tile = m.treasure_spots[0].beach
	m.treasure_spots[0].walk_tiles = 0
	m.wrecks[0].tile = m.treasure_spots[0].beach
	assert_true(_has(_problems(m), "wreck 0 tile and treasure spot 0 tile share tile"))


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
	m.crate_points.resize(5)
	m.wrecks.resize(5)
	m.captain_count = 5
	assert_gte(_problems(m).size(), 3)


func test_unfair_map_is_reported() -> void:
	var m: SeaMap = ValidMapBuilder.build()
	# Move dock 0's nearest wreck neighbours far away: take dock 0 to the middle.
	m.home_docks[0] = Vector2i(31, 19)
	var v: MapValidation = MapValidator.validate(m)
	assert_true(_has(v.problems, "unfair"))
	assert_lt(v.fairness_means[0], v.fairness_means[1] / 1.15)
	assert_almost_eq(v.fairness_means[1], v.fairness_means[2], 0.0001)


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
		w.landing = Vector2i(x, 0)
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
	# A dock ends a path, so the harbour dock sits beside the lane, not in it.
	var m: SeaMap = SeaMap.create(30, 3)
	m.captain_count = 2
	m.home_docks = [Vector2i(0, 1), Vector2i(29, 1)]
	var isl := IslandSite.new()
	isl.harbour = true
	isl.dock = Vector2i(10, 0)
	m.islands.append(isl)
	var t := TreasureSite.new()
	t.access = Vector2i(20, 1)
	m.treasure_spots.append(t)
	var v: MapValidation = MapValidator.validate(m)
	var root2: float = DistanceField.DIAGONAL_COST
	# Dock 0: to the dock 8 + diagonal to its approach cell (9,0), then one step.
	assert_almost_eq(v.fairness_means[0], (8.0 + root2 + 1.0 + 20.0) / 2.0, 0.001)
	assert_almost_eq(v.fairness_means[1], (17.0 + root2 + 1.0 + 9.0) / 2.0, 0.001)


func test_validate_timing_on_full_map() -> void:
	var m: SeaMap = ValidMapBuilder.build()
	var start: int = Time.get_ticks_msec()
	for i: int in 20:
		assert_true(MapValidator.validate(m).valid)
	var per_call: float = (Time.get_ticks_msec() - start) / 20.0
	gut.p("validate() on 64x40: %.1f ms per call" % per_call)


func test_dock_0_on_land_does_not_flood_unreachable_problems() -> void:
	var m: SeaMap = ValidMapBuilder.build()
	m.set_kind(m.home_docks[0], TileKind.Kind.ROCK)
	var p: Array[String] = _problems(m)
	assert_true(_has(p, "home dock 0"))
	assert_false(_has(p, "not reachable"))


func test_dock_on_land_has_infinite_mean_and_is_left_out_of_ratio() -> void:
	var m: SeaMap = ValidMapBuilder.build()
	m.set_kind(m.home_docks[2], TileKind.Kind.ROCK)
	var v: MapValidation = MapValidator.validate(m)
	assert_eq(v.fairness_means[2], INF)
	assert_true(is_finite(v.fairness_means[0]))
	assert_true(_has(v.problems, "home dock 2 cannot reach any loot site"))
	assert_false(_has(v.problems, "unfair"))


func test_duplicate_fish_points_are_reported() -> void:
	var m: SeaMap = ValidMapBuilder.build()
	m.crate_points[1] = m.crate_points[0]
	assert_true(_has(_problems(m), "fish point 0 and fish point 1 share tile"))


func test_fish_point_on_home_dock_is_reported() -> void:
	var m: SeaMap = ValidMapBuilder.build()
	m.crate_points[0] = m.home_docks[1]
	assert_true(_has(_problems(m), "home dock 1 and fish point 0 share tile"))


func test_shared_landing_is_rejected() -> void:
	var m: SeaMap = ValidMapBuilder.build()
	m.crate_points[0] = m.wrecks[3].landing
	assert_true(_has(_problems(m), "fish point 0 and wreck 3 landing share landing %s" % [m.wrecks[3].landing]),
			"fish on a landing")
	m = ValidMapBuilder.build()
	m.wrecks[1].landing = m.wrecks[0].landing
	assert_true(_has(_problems(m), "wreck 0 landing and wreck 1 landing share landing"), "two wrecks")
	m = ValidMapBuilder.build()
	m.beach_crates[0].landing = m.wrecks[0].landing
	assert_true(_has(_problems(m), "wreck 0 landing and beach crate 0 landing share landing"), "crate and wreck")
	m = ValidMapBuilder.build()
	m.treasure_spots[2].access = m.beach_crates[1].landing
	assert_true(_has(_problems(m), "beach crate 1 landing and treasure spot 2 access share landing"),
			"treasure and crate")
	m = ValidMapBuilder.build()
	m.wrecks[0].landing = m.home_docks[1]
	assert_true(_has(_problems(m), "home dock 1 and wreck 0 landing share landing"), "wreck on a home dock")
	m = ValidMapBuilder.build()
	m.beach_crates[0].landing = m.islands[0].dock
	assert_true(_has(_problems(m), "harbour island 0 dock and beach crate 0 landing share landing"),
			"crate on a harbour dock")


func test_valid_map_reports_no_shared_landing() -> void:
	assert_false(_has(_problems(ValidMapBuilder.build()), "share landing"))


func test_two_wrecks_on_one_tile_are_reported() -> void:
	var m: SeaMap = ValidMapBuilder.build()
	m.wrecks[1].tile = m.wrecks[0].tile
	assert_true(_has(_problems(m), "wreck 0 tile and wreck 1 tile share tile"))


func test_home_dock_on_harbour_dock_is_reported() -> void:
	var m: SeaMap = ValidMapBuilder.build()
	m.islands[0].dock = m.home_docks[0]
	assert_true(_has(_problems(m), "home dock 0 and harbour island 0 dock share tile"))


func test_harbour_dock_away_from_island_is_reported() -> void:
	var m: SeaMap = ValidMapBuilder.build()
	m.islands[0].dock = Vector2i(40, 30)
	assert_true(_has(_problems(m), "harbour island 0 dock (40, 30) is not beside the island"))


func test_harbour_dock_diagonal_to_island_is_accepted() -> void:
	var m: SeaMap = ValidMapBuilder.build()
	m.islands[1].dock = m.islands[1].tiles[0] + Vector2i(1, 1)
	assert_false(_has(_problems(m), "not beside the island"))


func test_treasure_access_two_boat_steps_from_its_beach_needs_boat_tiles_two() -> void:
	var m: SeaMap = ValidMapBuilder.build()
	m.treasure_spots[0].access = Vector2i(27, 3)
	assert_true(_has(_problems(m), "treasure spot 0 boat_tiles is 1 but the boat path is 2"))
	m.treasure_spots[0].boat_tiles = 2
	assert_true(MapValidator.validate(m).valid, str(_problems(m)))


func test_island_without_tiles_is_reported() -> void:
	var m: SeaMap = ValidMapBuilder.build()
	m.islands[2].tiles.clear()
	assert_true(_has(_problems(m), "island 2 has no tiles"))


func test_swapped_home_docks_are_reported() -> void:
	var m: SeaMap = ValidMapBuilder.build()
	var tmp: Vector2i = m.home_docks[0]
	m.home_docks[0] = m.home_docks[1]
	m.home_docks[1] = tmp
	var p: Array[String] = _problems(m)
	assert_true(_has(p, "home dock 0"))
	assert_true(_has(p, "home dock 1"))
	assert_true(_has(p, "not in its corner quadrant"))


func test_tile_in_two_islands_is_reported() -> void:
	var m: SeaMap = ValidMapBuilder.build()
	m.islands[2].tiles.append(m.islands[3].tiles[0])
	assert_true(_has(_problems(m), "is in both island 3 and island 2")
			or _has(_problems(m), "is in both island 2 and island 3"))


func test_mismatched_tile_data_returns_early_without_error() -> void:
	var m: SeaMap = ValidMapBuilder.build()
	m.tiles.resize(10)
	var p: Array[String] = _problems(m)
	assert_eq(p.size(), 1)
	assert_true(_has(p, "tile data has 10 entries"))


func test_two_treasure_spots_on_one_tile_are_reported() -> void:
	var m: SeaMap = ValidMapBuilder.build()
	m.treasure_spots[1].tile = m.treasure_spots[0].tile
	assert_true(_has(_problems(m), "treasure spot 0 tile and treasure spot 1 tile share tile"))


func test_landing_too_close_to_dock_is_rejected() -> void:
	var m: SeaMap = ValidMapBuilder.build()
	m.wrecks[0].landing = m.home_docks[0] + Vector2i(1, 1)
	assert_true(_has(_problems(m), "wreck 0 landing %s is too close to home dock 0" % [m.wrecks[0].landing]))
	m = ValidMapBuilder.build()
	m.beach_crates[0].landing = m.home_docks[0] + Vector2i(1, 0)
	assert_true(_has(_problems(m), "beach crate 0 landing %s is too close to home dock 0" % [m.beach_crates[0].landing]))
	m = ValidMapBuilder.build()
	m.crate_points[0] = m.home_docks[0] + Vector2i(0, 1)
	assert_true(_has(_problems(m), "fish point %s is too close to home dock 0" % [m.crate_points[0]]))


func test_beach_crate_landing_beside_a_harbour_dock_is_allowed() -> void:
	var m: SeaMap = ValidMapBuilder.build()
	m.beach_crates[0].landing = m.islands[0].dock + Vector2i(1, 0)  # distinct from the dock
	assert_false(_has(_problems(m), "too close to harbour"))


func test_wreck_landing_next_to_a_harbour_dock_is_reported() -> void:
	var m: SeaMap = ValidMapBuilder.build()
	m.wrecks[0].landing = m.islands[0].dock + Vector2i(1, 1)
	assert_true(_has(_problems(m), "wreck 0 landing %s is too close to harbour island 0 dock" % [m.wrecks[0].landing]))


func test_wreck_landing_two_tiles_from_a_home_dock_is_allowed() -> void:
	var m: SeaMap = ValidMapBuilder.build()
	m.wrecks[0].landing = m.home_docks[0] + Vector2i(2, 0)
	assert_false(_has(_problems(m), "too close"))


func test_treasure_access_next_to_a_harbour_dock_is_reported() -> void:
	var m: SeaMap = ValidMapBuilder.build()
	var dock: Vector2i = m.islands[0].dock
	m.treasure_spots[0].access = dock + Vector2i(0, -1)
	assert_true(_has(_problems(m), "treasure spot 0 access %s is too close to harbour island 0 dock" % [dock + Vector2i(0, -1)]))


func test_wreck_next_to_a_plain_islands_tiles_is_not_a_dock_problem() -> void:
	var m: SeaMap = ValidMapBuilder.build()
	m.wrecks[0].landing = m.islands[2].tiles[0] + Vector2i(0, 1)
	assert_false(_has(_problems(m), "too close"))


func test_fish_point_beside_land_is_not_open_and_is_reported() -> void:
	var m: SeaMap = ValidMapBuilder.build()
	m.crate_points[0] = m.wrecks[0].tile + Vector2i(0, -1)  # a shore cell: reachable? no, closed
	var p: Array[String] = _problems(m)
	assert_true(_has(p, "fish point 0 %s is not open" % [m.crate_points[0]]))


func test_home_dock_without_an_approach_cell_is_reported() -> void:
	var m: SeaMap = ValidMapBuilder.build()
	var d: Vector2i = m.home_docks[0]
	for c: Vector2i in [Vector2i(0, 0), Vector2i(3, 1), Vector2i(1, 3)]:  # closes all four approach cells
		m.set_kind(c, TileKind.Kind.ROCK)
	assert_true(_has(_problems(m), "home dock 0 %s has no approach cell" % [d]))


func test_harbour_dock_without_an_approach_cell_is_reported() -> void:
	var m: SeaMap = ValidMapBuilder.build()
	var dock: Vector2i = m.islands[1].dock
	m.set_kind(dock + Vector2i(-2, -2), TileKind.Kind.ROCK)
	m.set_kind(dock + Vector2i(2, -2), TileKind.Kind.ROCK)
	m.set_kind(dock + Vector2i(-2, 2), TileKind.Kind.ROCK)
	m.set_kind(dock + Vector2i(2, 2), TileKind.Kind.ROCK)
	m.set_kind(dock + Vector2i(0, -2), TileKind.Kind.ROCK)
	assert_true(_has(_problems(m), "harbour island 1 dock %s has no approach cell" % [dock]))


func test_island_with_a_dock_on_a_pier_is_attached_by_its_pier() -> void:
	var m: SeaMap = ValidMapBuilder.build()
	var isl: IslandSite = m.islands[1]  # tile (20,12), dock (20,11)
	isl.dock = Vector2i(20, 9)
	var pier: Array[Vector2i] = [Vector2i(20, 11), Vector2i(20, 10)]
	isl.pier = pier
	assert_true(MapValidator.validate(m).valid, str(_problems(m)))
	var bent: Array[Vector2i] = [Vector2i(20, 11), Vector2i(21, 11)]
	isl.pier = bent
	assert_true(_has(_problems(m), "harbour island 1 dock %s is not beside the island or its pier" % [isl.dock]))
	var detached: Array[Vector2i] = [Vector2i(20, 10)]
	isl.pier = detached
	isl.dock = Vector2i(20, 9)
	assert_true(_has(_problems(m), "is not beside the island or its pier"))


func test_pier_cells_are_closed_to_ships_but_the_dock_is_reachable() -> void:
	var m: SeaMap = ValidMapBuilder.build()
	var isl: IslandSite = m.islands[1]
	isl.dock = Vector2i(20, 9)
	isl.pier = [Vector2i(20, 11), Vector2i(20, 10)] as Array[Vector2i]
	var field: DistanceField = DistanceField.from(m, m.home_docks[0])
	assert_false(field.is_reachable(Vector2i(20, 10)), "pier cell")
	assert_true(field.is_reachable(Vector2i(20, 9)), "the dock at the pier end")


func test_no_open_edge_cell_for_merchants_is_reported() -> void:
	var m: SeaMap = ValidMapBuilder.build()
	for x: int in m.width:
		m.set_kind(Vector2i(x, 0), TileKind.Kind.ROCK)
		m.set_kind(Vector2i(x, m.height - 1), TileKind.Kind.ROCK)
	for y: int in m.height:
		m.set_kind(Vector2i(0, y), TileKind.Kind.ROCK)
		m.set_kind(Vector2i(m.width - 1, y), TileKind.Kind.ROCK)
	assert_true(_has(_problems(m), "no open map-edge cell"))


func test_stop_cell_in_an_enclosed_pool_has_no_boat_path() -> void:
	var m: SeaMap = ValidMapBuilder.build()
	var w: WreckSite = m.wrecks[0]
	var pool := Vector2i(2, 8)
	for dy: int in range(-2, 3):
		for dx: int in range(-2, 3):
			var c: Vector2i = pool + Vector2i(dx, dy)
			if maxi(absi(dx), absi(dy)) == 2 and m.get_kind(c) == TileKind.Kind.SEA:
				m.set_kind(c, TileKind.Kind.ROCK)
	w.landing = pool
	assert_true(_has(_problems(m), "wreck 0 stop cell %s has no boat path to beach %s" % [pool, w.tile]))


func _with_home_pier(dock: Vector2i, pier: Array[Vector2i]) -> SeaMap:
	var m: SeaMap = ValidMapBuilder.build()
	m.home_docks[0] = dock
	m.home_piers = [pier, [], [], []]
	m.set_kind(Vector2i(0, 1), TileKind.Kind.SAND)  # the home island beside the pier start
	return m


func test_straight_home_pier_beside_land_is_not_reported() -> void:
	var m: SeaMap = _with_home_pier(Vector2i(3, 1), [Vector2i(1, 1), Vector2i(2, 1)] as Array[Vector2i])
	assert_false(_has(_problems(m), "home pier 0"), str(_problems(m)))


func test_bent_home_pier_is_reported() -> void:
	var m: SeaMap = _with_home_pier(Vector2i(3, 1), [Vector2i(1, 1), Vector2i(2, 2)] as Array[Vector2i])
	assert_true(_has(_problems(m), "home pier 0 is not a straight run"))


func test_home_pier_not_beside_land_is_reported() -> void:
	var m: SeaMap = _with_home_pier(Vector2i(4, 1), [Vector2i(2, 1), Vector2i(3, 1)] as Array[Vector2i])
	assert_true(_has(_problems(m), "home pier 0 does not start beside land"))


func test_home_pier_longer_than_the_dock_shift_is_reported() -> void:
	var pier: Array[Vector2i] = [Vector2i(1, 1), Vector2i(2, 1), Vector2i(3, 1), Vector2i(4, 1)]
	var m: SeaMap = _with_home_pier(Vector2i(5, 1), pier)
	assert_true(_has(_problems(m), "home pier 0 is 4 cells long"))


func test_harbour_pier_longer_than_the_dock_shift_is_reported() -> void:
	var m: SeaMap = ValidMapBuilder.build()
	var isl: IslandSite = m.islands[1]  # tile (20,12)
	isl.dock = Vector2i(20, 7)
	isl.pier = [Vector2i(20, 11), Vector2i(20, 10), Vector2i(20, 9), Vector2i(20, 8)] as Array[Vector2i]
	assert_true(_has(_problems(m), "harbour island 1 pier is 4 cells long"))


func test_validator_reports_site_with_no_candidate() -> void:
	var m: SeaMap = ValidMapBuilder.build()
	# A wreck on a sand tile in the corner, wholly inside home dock 0's waters.
	m.set_kind(Vector2i(0, 0), TileKind.Kind.SAND)
	m.islands[m.islands.size() - 4].tiles.append(Vector2i(0, 0))
	m.wrecks[0].tile = Vector2i(0, 0)
	assert_true(_has(_problems(m), "wreck site 0 has no beaching candidate"))
	assert_false(_has(_problems(ValidMapBuilder.build()), "no beaching candidate"))
