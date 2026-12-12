extends GutTest


func _rich_map() -> SeaMap:
	var m: SeaMap = MapFixtures.from_rows([
		"....",
		".#g.",
		".r..",
	])
	assert_not_null(m)
	m.seed = 9007199254740993  # beyond double precision
	m.captain_count = 3
	m.home_docks = [Vector2i(0, 0), Vector2i(3, 0), Vector2i(3, 2)]
	var isl := IslandSite.new()
	isl.id = 1
	isl.tiles = [Vector2i(1, 1), Vector2i(2, 1)]
	isl.harbour = true
	isl.dock = Vector2i(1, 0)
	m.islands = [isl]
	var w := WreckSite.new()
	w.id = 2
	w.tile = Vector2i(2, 1)
	w.landing = Vector2i(3, 1)
	w.cargo = ["wood", "fish"]
	w.gold = 2
	w.map_piece = true
	m.wrecks = [w]
	var t := TreasureSite.new()
	t.id = 3
	t.tile = Vector2i(1, 1)
	t.access = Vector2i(1, 0)
	t.beach = Vector2i(1, 1)
	m.treasure_spots = [t]
	var b := BeachCrateSite.new()
	b.id = 0
	b.tile = Vector2i(1, 1)
	b.landing = Vector2i(0, 1)
	m.beach_crates = [b]
	m.crate_points = [Vector2i(2, 2), Vector2i(0, 2)]
	return m


func test_new_map_is_all_sea() -> void:
	var m: SeaMap = SeaMap.create(5, 4)
	assert_eq(m.tiles.size(), 20)
	assert_true(m.is_sailable(Vector2i(4, 3)))


func test_size_for_three_captains() -> void:
	assert_eq(SeaMap.size_for(3), Vector2i(48, 30))


func test_size_for_four_captains() -> void:
	assert_eq(SeaMap.size_for(4), Vector2i(64, 40))


func test_size_for_unsupported_count_is_zero() -> void:
	assert_eq(SeaMap.size_for(2), Vector2i.ZERO)
	assert_eq(SeaMap.size_for(0), Vector2i.ZERO)
	assert_eq(SeaMap.size_for(5), Vector2i.ZERO)


func test_in_bounds_edges() -> void:
	var m: SeaMap = SeaMap.create(3, 2)
	assert_true(m.in_bounds(Vector2i(0, 0)))
	assert_true(m.in_bounds(Vector2i(2, 1)))
	assert_false(m.in_bounds(Vector2i(3, 1)))
	assert_false(m.in_bounds(Vector2i(2, 2)))
	assert_false(m.in_bounds(Vector2i(-1, 0)))
	assert_false(m.in_bounds(Vector2i(0, -1)))


func test_set_and_get_kind() -> void:
	var m: SeaMap = SeaMap.create(3, 3)
	m.set_kind(Vector2i(1, 2), TileKind.Kind.GRASS)
	assert_eq(m.get_kind(Vector2i(1, 2)), TileKind.Kind.GRASS)
	assert_eq(m.get_kind(Vector2i(2, 1)), TileKind.Kind.SEA)


func test_out_of_bounds_cell_is_not_sailable_and_reads_as_rock() -> void:
	var m: SeaMap = SeaMap.create(3, 3)
	assert_false(m.is_sailable(Vector2i(-1, 0)))
	assert_eq(m.get_kind(Vector2i(5, 5)), TileKind.Kind.ROCK)


func test_set_kind_out_of_bounds_is_ignored() -> void:
	var m: SeaMap = SeaMap.create(3, 3)
	m.set_kind(Vector2i(3, 0), TileKind.Kind.ROCK)
	assert_eq(m.tiles.count(TileKind.Kind.ROCK), 0)


func test_land_is_not_sailable() -> void:
	var m: SeaMap = _rich_map()
	assert_false(m.is_sailable(Vector2i(1, 1)))
	assert_true(m.is_sailable(Vector2i(0, 0)))


func test_dict_round_trip_restores_everything() -> void:
	var m: SeaMap = _rich_map()
	var r: SeaMap = SeaMap.from_dict(m.to_dict())
	assert_eq(r.width, 4)
	assert_eq(r.height, 3)
	assert_eq(r.seed, 9007199254740993)
	assert_eq(r.captain_count, 3)
	assert_eq(r.tiles, m.tiles)
	assert_eq(r.home_docks, m.home_docks)
	assert_eq(r.islands.size(), 1)
	assert_eq(r.islands[0].dock, Vector2i(1, 0))
	assert_eq(r.wrecks[0].cargo, ["wood", "fish"] as Array[String])
	assert_eq(r.treasure_spots[0].access, Vector2i(1, 0))
	assert_eq(r.crate_points, m.crate_points)
	assert_eq(r.wrecks[0].landing, Vector2i(3, 1))
	assert_eq(r.treasure_spots[0].beach, Vector2i(1, 1))


func test_sea_map_round_trips_beach_crates() -> void:
	var m: SeaMap = _rich_map()
	var r: SeaMap = SeaMap.from_dict(m.to_dict())
	assert_eq(r.beach_crates.size(), 1)
	assert_eq(r.beach_crates[0].tile, Vector2i(1, 1))
	assert_eq(r.beach_crates[0].landing, Vector2i(0, 1))
	assert_eq(StateHash.of(r.to_dict()), StateHash.of(m.to_dict()))


func test_tiles_serialise_as_one_digit_string_per_row() -> void:
	var d: Dictionary = _rich_map().to_dict()
	assert_eq(d["tiles"], ["0000", "0120", "0300"])


func test_json_round_trip_keeps_hash() -> void:
	var m: SeaMap = _rich_map()
	var d: Dictionary = m.to_dict()
	var parsed: Dictionary = JSON.parse_string(JSON.stringify(d, "", true, true))
	assert_eq(StateHash.of(SeaMap.from_dict(parsed).to_dict()), StateHash.of(d))
	assert_false(StateHash.has_unsupported(d))


func _good() -> Dictionary:
	return {"width": 2, "height": 2, "tiles": ["00", "03"]}


func test_from_dict_accepts_minimal_valid_input() -> void:
	assert_not_null(SeaMap.from_dict(_good()))


func test_from_dict_rejects_non_positive_size() -> void:
	var d: Dictionary = _good()
	d["width"] = 0
	assert_null(SeaMap.from_dict(d))
	d = _good()
	d["height"] = -2
	assert_null(SeaMap.from_dict(d))


func test_from_dict_rejects_wrong_row_count() -> void:
	var d: Dictionary = _good()
	d["tiles"] = ["00"]
	assert_null(SeaMap.from_dict(d))


func test_from_dict_rejects_wrong_row_length() -> void:
	var d: Dictionary = _good()
	d["tiles"] = ["000", "03"]
	assert_null(SeaMap.from_dict(d))


func test_from_dict_rejects_bad_tile_character() -> void:
	var d: Dictionary = _good()
	d["tiles"] = ["00", "04"]
	assert_null(SeaMap.from_dict(d))
	d["tiles"] = ["0x", "00"]
	assert_null(SeaMap.from_dict(d))


func test_from_dict_rejects_malformed_sites_and_cells() -> void:
	var d: Dictionary = _good()
	d["crate_points"] = [[1]]
	assert_null(SeaMap.from_dict(d))
	d = _good()
	d["home_docks"] = ["a"]
	assert_null(SeaMap.from_dict(d))
	d = _good()
	d["wrecks"] = [{"tile": [1]}]
	assert_null(SeaMap.from_dict(d))
	d = _good()
	d["beach_crates"] = [{"tile": [1], "landing": [0, 0]}]
	assert_null(SeaMap.from_dict(d))
	d = _good()
	d["beach_crates"] = [{"tile": [1, 1], "landing": "x"}]
	assert_null(SeaMap.from_dict(d))


func test_get_island_finds_by_id_or_returns_null() -> void:
	var m: SeaMap = SeaMap.create(4, 4)
	var a := IslandSite.new()
	a.id = 7
	m.islands.append(a)
	assert_eq(m.get_island(7), a)
	assert_null(m.get_island(1))


func test_home_piers_round_trip() -> void:
	var m: SeaMap = _rich_map()
	m.home_piers = [[Vector2i(1, 1), Vector2i(2, 1)] as Array[Vector2i], [] as Array[Vector2i]]
	var parsed: Dictionary = JSON.parse_string(JSON.stringify(m.to_dict(), "", true, true))
	var r: SeaMap = SeaMap.from_dict(parsed)
	assert_eq(r.home_piers.size(), 2)
	assert_eq(r.home_piers[0], [Vector2i(1, 1), Vector2i(2, 1)] as Array[Vector2i])
	assert_true((r.home_piers[1] as Array).is_empty())
	assert_eq(StateHash.of(r.to_dict()), StateHash.of(m.to_dict()))


func test_malformed_home_piers_give_null() -> void:
	var d: Dictionary = _rich_map().to_dict()
	d["home_piers"] = [[[1]]]
	assert_null(SeaMap.from_dict(d))
	d["home_piers"] = "x"
	assert_null(SeaMap.from_dict(d))
	d["home_piers"] = ["x"]
	assert_null(SeaMap.from_dict(d))
