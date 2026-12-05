extends GutTest

const SEEDS: Array[int] = [1, 2, 3, 42, 777, 2024]


func _gen(seed: int, captains: int) -> SeaMap:
	return MapGenerator.generate(seed, captains)


func _island_of(m: SeaMap, cell: Vector2i) -> int:
	for isl: IslandSite in m.islands:
		if isl.tiles.has(cell):
			return isl.id
	return -1


func test_same_seed_and_count_give_identical_maps() -> void:
	for captains: int in [3, 4]:
		var a: Dictionary = _gen(11, captains).to_dict()
		var b: Dictionary = _gen(11, captains).to_dict()
		assert_eq(StateHash.of(a), StateHash.of(b), "%d captains" % captains)


func test_different_seeds_give_different_maps() -> void:
	var hashes: Dictionary = {}
	for s: int in SEEDS:
		hashes[StateHash.of(_gen(s, 4).to_dict())] = true
	assert_eq(hashes.size(), SEEDS.size())


func test_map_remembers_its_seed_even_after_retries() -> void:
	for s: int in SEEDS:
		assert_eq(_gen(s, 3).seed, s)


func test_sizes_match_captain_count() -> void:
	var three: SeaMap = _gen(5, 3)
	assert_eq(Vector2i(three.width, three.height), Vector2i(48, 30))
	assert_eq(three.home_docks.size(), 3)
	assert_eq(three.captain_count, 3)
	var four: SeaMap = _gen(5, 4)
	assert_eq(Vector2i(four.width, four.height), Vector2i(64, 40))
	assert_eq(four.home_docks.size(), 4)


func test_unsupported_captain_count_gives_no_map() -> void:
	var r: GeneratedMap = MapGenerator.generate_with_report(1, 2)
	assert_null(r.map)
	assert_eq(r.attempts, 0)


func test_report_counts_attempts_from_one() -> void:
	var r: GeneratedMap = MapGenerator.generate_with_report(9, 4)
	assert_between(r.attempts, 1, MapGenerator.MAX_ATTEMPTS)
	assert_true(MapValidator.validate(r.map).valid)


func test_generated_maps_pass_the_validator() -> void:
	for s: int in SEEDS:
		for captains: int in [3, 4]:
			var v: MapValidation = MapValidator.validate(_gen(s, captains))
			assert_true(v.valid, "seed %d, %d captains: %s" % [s, captains, v.problems])


func test_counts_are_within_map_rules() -> void:
	for s: int in SEEDS:
		var m: SeaMap = _gen(s, 4)
		var harbours: int = 0
		for isl: IslandSite in m.islands:
			harbours += 1 if isl.harbour else 0
		var pieces: int = 0
		for w: WreckSite in m.wrecks:
			pieces += 1 if w.map_piece else 0
		assert_between(m.islands.size(), MapRules.ISLANDS_MIN, MapRules.ISLANDS_MAX)
		assert_between(harbours, MapRules.HARBOUR_ISLANDS_MIN, MapRules.HARBOUR_ISLANDS_MAX)
		assert_between(m.wrecks.size(), MapRules.WRECKS_MIN, MapRules.WRECKS_MAX)
		assert_between(m.crate_points.size(), MapRules.CRATE_POINTS_MIN, MapRules.CRATE_POINTS_MAX)
		assert_gte(pieces, 1, "seed %d has a map piece" % s)
		assert_between(m.treasure_spots.size(), pieces + MapRules.TREASURE_EXTRA_MIN, pieces + MapRules.TREASURE_EXTRA_MAX)


func test_wrecks_hold_two_to_four_cargo_and_one_to_three_gold() -> void:
	for w: WreckSite in _gen(8, 4).wrecks:
		assert_between(w.cargo.size(), 2, 4)
		assert_between(w.gold, 1, 3)
		for c: String in w.cargo:
			assert_true(c == "wood" or c == "fish", c)


func test_home_waters_are_free_of_other_islands_and_loot() -> void:
	var r2: int = HomePlacer.HOME_RADIUS * HomePlacer.HOME_RADIUS
	for s: int in SEEDS:
		var m: SeaMap = _gen(s, 4)
		var loot: Array[Vector2i] = MapFairness.loot_sites(m)
		for dock: Vector2i in m.home_docks:
			for isl: IslandSite in m.islands:
				for t: Vector2i in isl.tiles:
					assert_gt((t - dock).length_squared(), r2, "seed %d island %d near dock %s" % [s, isl.id, dock])
			for c: Vector2i in loot:
				assert_gt((c - dock).length_squared(), r2, "seed %d loot %s near dock %s" % [s, c, dock])


func test_each_home_dock_has_a_home_islet_beside_it_that_is_not_an_island() -> void:
	for s: int in SEEDS:
		var m: SeaMap = _gen(s, 3)
		for dock: Vector2i in m.home_docks:
			var land: int = 0
			for d: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
				var n: Vector2i = dock + d
				if not m.is_sailable(n) and m.in_bounds(n):
					land += 1
					assert_eq(_island_of(m, n), -1, "seed %d islet %s is in islands" % [s, n])
			assert_gt(land, 0, "seed %d dock %s has no islet" % [s, dock])


func test_islands_are_separated_by_at_least_one_sea_tile() -> void:
	for s: int in SEEDS:
		var m: SeaMap = _gen(s, 4)
		for y: int in m.height:
			for x: int in m.width:
				var a := Vector2i(x, y)
				if m.is_sailable(a):
					continue
				for d: Vector2i in [Vector2i(1, 0), Vector2i(0, 1), Vector2i(1, 1), Vector2i(1, -1)]:
					var b: Vector2i = a + d
					if m.in_bounds(b) and not m.is_sailable(b):
						assert_eq(_body_of(m, a), _body_of(m, b), "seed %d: land %s and %s touch across bodies" % [s, a, b])


## Island id for island tiles, 1000 + nearest dock slot for home islet tiles.
func _body_of(m: SeaMap, cell: Vector2i) -> int:
	var id: int = _island_of(m, cell)
	if id >= 0:
		return id
	var best: int = 0
	for i: int in m.home_docks.size():
		if (m.home_docks[i] - cell).length_squared() < (m.home_docks[best] - cell).length_squared():
			best = i
	return 1000 + best


func test_islands_are_land_with_a_sand_edge() -> void:
	var m: SeaMap = _gen(4, 4)
	for isl: IslandSite in m.islands:
		var has_sand: bool = false
		for t: Vector2i in isl.tiles:
			assert_false(m.is_sailable(t), "island %d tile %s is sea" % [isl.id, t])
			has_sand = has_sand or m.get_kind(t) == TileKind.Kind.SAND
		assert_true(has_sand, "island %d has a sand edge" % isl.id)


func test_islands_are_varied_in_size() -> void:
	var smallest: int = 1000
	var largest: int = 0
	for s: int in SEEDS:
		for isl: IslandSite in _gen(s, 4).islands:
			smallest = mini(smallest, isl.tiles.size())
			largest = maxi(largest, isl.tiles.size())
	assert_lte(smallest, 6)
	assert_gte(largest, 20)


func test_harbour_docks_touch_their_island_and_prefer_orthogonal_neighbours() -> void:
	for s: int in SEEDS:
		var m: SeaMap = _gen(s, 4)
		for isl: IslandSite in m.islands:
			if not isl.harbour:
				continue
			var touches: bool = false
			for t: Vector2i in isl.tiles:
				if maxi(absi(t.x - isl.dock.x), absi(t.y - isl.dock.y)) == 1:
					touches = true
			assert_true(touches, "seed %d island %d dock %s" % [s, isl.id, isl.dock])


func test_treasure_sits_on_sand_with_sea_access_beside_it() -> void:
	for s: int in SEEDS:
		var m: SeaMap = _gen(s, 3)
		for t: TreasureSite in m.treasure_spots:
			assert_eq(m.get_kind(t.tile), TileKind.Kind.SAND)
			assert_true(m.is_sailable(t.access))
			assert_eq(maxi(absi(t.tile.x - t.access.x), absi(t.tile.y - t.access.y)), 1)
			assert_ne(_island_of(m, t.tile), -1, "treasure is on an island")


func test_home_docks_are_in_their_slot_corners() -> void:
	var m: SeaMap = _gen(6, 4)
	assert_lt(m.home_docks[0].x, 32)
	assert_lt(m.home_docks[0].y, 20)
	assert_gte(m.home_docks[1].x, 32)
	assert_lt(m.home_docks[1].y, 20)
	assert_gte(m.home_docks[2].x, 32)
	assert_gte(m.home_docks[2].y, 20)
	assert_lt(m.home_docks[3].x, 32)
	assert_gte(m.home_docks[3].y, 20)


func test_attempt_seeds_differ_per_attempt_and_first_is_the_seed() -> void:
	assert_eq(MapGenerator._attempt_seed(77, 1), 77)
	assert_ne(MapGenerator._attempt_seed(77, 2), MapGenerator._attempt_seed(77, 3))
	assert_eq(MapGenerator._attempt_seed(77, 2), MapGenerator._attempt_seed(77, 2))
