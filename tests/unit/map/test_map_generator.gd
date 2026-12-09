extends GutTest

const SEEDS: Array[int] = [1, 2, 3, 42, 777, 2024]
## A seed whose first candidate is rejected (found by scanning seeds).
const RETRY_SEED: int = 824
const RETRY_CAPTAINS: int = 4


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
		assert_between(m.crate_points.size(), MapRules.FISH_POINTS_MIN, MapRules.FISH_POINTS_MAX)
		assert_between(m.beach_crates.size(), MapRules.BEACH_CRATES_MIN, MapRules.BEACH_CRATES_MAX)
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


func test_each_home_dock_has_a_home_island_beside_it_that_is_not_an_island() -> void:
	for s: int in SEEDS:
		var m: SeaMap = _gen(s, 3)
		for slot: int in m.home_docks.size():
			var dock: Vector2i = m.home_docks[slot]
			var pier: Array = m.home_piers[slot]
			var land: int = 0
			for d: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
				var n: Vector2i = (pier[0] if not pier.is_empty() else dock) + d  # a moved dock sits at the end of its pier
				if not m.is_sailable(n) and m.in_bounds(n):
					land += 1
					assert_eq(_island_of(m, n), -1, "seed %d home island %s is in islands" % [s, n])
			assert_gt(land, 0, "seed %d dock %s has no home island" % [s, dock])


func test_islands_are_separated_by_the_island_gap() -> void:
	for s: int in SEEDS:
		var m: SeaMap = _gen(s, 4)
		var gap: int = MapRules.ISLAND_GAP
		for y: int in m.height:
			for x: int in m.width:
				var a := Vector2i(x, y)
				if m.is_sailable(a):
					continue
				for dy: int in range(-gap, gap + 1):
					for dx: int in range(-gap, gap + 1):
						var b: Vector2i = a + Vector2i(dx, dy)
						if m.in_bounds(b) and not m.is_sailable(b):
							assert_eq(_body_of(m, a), _body_of(m, b),
									"seed %d: land %s and %s are within %d tiles across bodies" % [s, a, b, gap])


## Island id for island tiles, 1000 + nearest dock slot for home island tiles.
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
	var orthogonal: int = 0
	var diagonal: int = 0
	for s: int in SEEDS:
		var m: SeaMap = _gen(s, 4)
		for isl: IslandSite in m.islands:
			if not isl.harbour:
				continue
			var ortho_touch: bool = false
			var touches: bool = false
			for t: Vector2i in isl.tiles:
				var d: Vector2i = (t - isl.dock).abs()
				touches = touches or maxi(d.x, d.y) == 1
				ortho_touch = ortho_touch or d.x + d.y == 1
			assert_true(touches, "seed %d island %d dock %s" % [s, isl.id, isl.dock])
			if ortho_touch:
				orthogonal += 1
			else:
				diagonal += 1
				assert_false(_has_free_orthogonal_sea(m, isl), "seed %d island %d took a diagonal dock" % [s, isl.id])
	assert_gt(orthogonal, diagonal * 4, "diagonal docks are the exception")


## True if an orthogonal sea neighbour of the island lies outside home waters
## and off the map edge margin (so it could have been the dock).
func _has_free_orthogonal_sea(m: SeaMap, isl: IslandSite) -> bool:
	for t: Vector2i in isl.tiles:
		for d: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
			var n: Vector2i = t + d
			if not m.is_sailable(n) or n.x < 1 or n.y < 1 or n.x > m.width - 2 or n.y > m.height - 2:
				continue
			var home: bool = false
			for dock: Vector2i in m.home_docks:
				home = home or (n - dock).length_squared() <= HomePlacer.HOME_RADIUS * HomePlacer.HOME_RADIUS
			if not home:
				return true
	return false


func test_treasure_lies_on_an_island_with_an_open_stop_cell_and_a_boat_path() -> void:
	for s: int in SEEDS:
		var m: SeaMap = _gen(s, 3)
		for t: TreasureSite in m.treasure_spots:
			assert_true(m.get_kind(t.tile) in [TileKind.Kind.SAND, TileKind.Kind.GRASS])
			assert_eq(m.get_kind(t.beach), TileKind.Kind.SAND)
			assert_true(Passability.is_open(m, t.access))
			assert_between(t.boat_tiles, 1, MapRules.MAX_BOAT_TILES)
			assert_eq(t.boat_tiles, BoatPath.tiles(m, t.access, t.beach))
			assert_ne(_island_of(m, t.tile), -1, "treasure is on an island")


func test_wrecks_lie_on_sand_with_an_open_stop_cell() -> void:
	for s: int in SEEDS:
		var m: SeaMap = _gen(s, 4)
		for w: WreckSite in m.wrecks:
			assert_eq(m.get_kind(w.tile), TileKind.Kind.SAND, "seed %d wreck %d" % [s, w.id])
			assert_true(Passability.is_open(m, w.landing))
			assert_between(w.boat_tiles, 1, MapRules.MAX_BOAT_TILES)
			assert_eq(w.boat_tiles, BoatPath.tiles(m, w.landing, w.tile))
			assert_ne(_island_of(m, w.tile), -1, "wreck is on a listed island")


func test_wood_crates_lie_on_land_with_an_open_stop_cell() -> void:
	for s: int in SEEDS:
		var m: SeaMap = _gen(s, 3)
		for b: BeachCrateSite in m.beach_crates:
			assert_true(m.get_kind(b.tile) in [TileKind.Kind.SAND, TileKind.Kind.GRASS])
			assert_eq(m.get_kind(b.beach), TileKind.Kind.SAND)
			assert_true(Passability.is_open(m, b.landing))
			assert_between(b.boat_tiles, 1, MapRules.MAX_BOAT_TILES)
			assert_eq(b.boat_tiles, BoatPath.tiles(m, b.landing, b.beach))
			assert_lte(b.walk_tiles, MapRules.CRATE_MAX_WALK)


func test_no_beach_crate_or_wreck_on_a_home_island() -> void:
	for s: int in SEEDS:
		var m: SeaMap = _gen(s, 4)
		var listed: Dictionary = LandPath.land_tiles(m)
		for w: WreckSite in m.wrecks:
			assert_true(listed.has(w.tile), "seed %d wreck %d is on a home island" % [s, w.id])
		for b: BeachCrateSite in m.beach_crates:
			assert_true(listed.has(b.tile), "seed %d beach crate %d is on a home island" % [s, b.id])


func test_fish_points_are_reachable_sea() -> void:
	for s: int in SEEDS:
		var m: SeaMap = _gen(s, 4)
		var field: DistanceField = DistanceField.from(m, m.home_docks[0])
		for c: Vector2i in m.crate_points:
			assert_true(m.is_sailable(c))
			assert_true(field.is_reachable(c), "seed %d fish %s" % [s, c])


func test_treasure_walk_tiles_match_land_path() -> void:
	for s: int in SEEDS:
		var m: SeaMap = _gen(s, 4)
		for t: TreasureSite in m.treasure_spots:
			assert_eq(t.walk_tiles, LandPath.walk_tiles(m, t.beach, t.tile))
			assert_eq(t.walk_tiles, LandPath.find(m, t.beach, t.tile).size() - 1)


func test_treasure_may_lie_inland_within_max_walk() -> void:
	var inland: int = 0
	for s: int in range(1, 41):
		for t: TreasureSite in _gen(s, 3 + s % 2).treasure_spots:
			assert_lte(t.walk_tiles, MapRules.TREASURE_MAX_WALK)
			if t.walk_tiles > 0:
				inland += 1
	assert_gt(inland, 0, "some treasure lies inland")


func test_generated_landings_are_pairwise_distinct() -> void:
	for s: int in SEEDS:
		var m: SeaMap = _gen(s, 4)
		var seen: Dictionary = {}
		var cells: Array[Vector2i] = []
		for w: WreckSite in m.wrecks:
			cells.append(w.landing)
		for b: BeachCrateSite in m.beach_crates:
			cells.append(b.landing)
		for t: TreasureSite in m.treasure_spots:
			cells.append(t.access)
		cells.append_array(m.crate_points)
		cells.append_array(m.home_docks)
		for isl: IslandSite in m.islands:
			if isl.harbour:
				cells.append(isl.dock)
		for c: Vector2i in cells:
			assert_false(seen.has(c), "seed %d: %s used twice" % [s, c])
			seen[c] = true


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


func test_extreme_seeds_give_valid_maps_that_store_their_seed() -> void:
	for s: int in [-1, 0, 9223372036854775807, -9223372036854775808]:
		for captains: int in [3, 4]:
			var m: SeaMap = _gen(s, captains)
			assert_not_null(m, "seed %d" % s)
			assert_eq(m.seed, s)
			assert_true(MapValidator.validate(m).valid, "seed %d, %d captains" % [s, captains])


func test_retry_path_gives_a_valid_map_with_the_original_seed() -> void:
	var r: GeneratedMap = MapGenerator.generate_with_report(RETRY_SEED, RETRY_CAPTAINS)
	assert_gt(r.attempts, 1, "pinned seed still needs a retry (re-pin if generation changed)")
	assert_true(MapValidator.validate(r.map).valid)
	assert_eq(r.map.seed, RETRY_SEED)


func test_retry_result_is_deterministic() -> void:
	var a: Dictionary = _gen(RETRY_SEED, RETRY_CAPTAINS).to_dict()
	var b: Dictionary = _gen(RETRY_SEED, RETRY_CAPTAINS).to_dict()
	assert_eq(StateHash.of(a), StateHash.of(b))


func test_home_dock_keeps_its_approach_cell_in_generated_maps() -> void:
	var moved: int = 0
	for s: int in SEEDS:
		var m: SeaMap = _gen(s, 4)
		for slot: int in m.home_docks.size():
			var pier: Array[Vector2i] = []
			pier.assign(m.home_piers[slot])
			assert_true(DockFit.has_approach(m, m.home_docks[slot], pier), "seed %d slot %d" % [s, slot])
			assert_lte(pier.size(), MapRules.DOCK_MAX_SHIFT)
			if not pier.is_empty():
				moved += 1
	gut.p("home docks on a pier in %d of %d" % [moved, SEEDS.size() * 4])


func test_every_island_has_a_beach_with_a_legal_stop_cell() -> void:
	for s: int in SEEDS:
		var m: SeaMap = _gen(s, 3)
		var field: DistanceField = DistanceField.from(m, m.home_docks[0])
		var scan: BeachScan = BeachScan.scan(m, BeachScan.legal_stops(m, field))
		for isl: IslandSite in m.islands:
			assert_true(scan.island_ids.has(isl.id), "seed %d island %d" % [s, isl.id])
		assert_gte(m.islands.size(), MapRules.ISLANDS_MIN)
		for i: int in m.islands.size():
			assert_eq(m.islands[i].id, i, "ids are renumbered from 0")
