extends GutTest


func _written(seed: int) -> SeaMap:
	var m: SeaMap = SeaMap.create(20, 20)
	for i: int in 3:
		var isl := IslandSite.new()
		isl.id = i
		isl.tiles = [Vector2i(5 + i * 4, 5)] as Array[Vector2i]
		m.islands.append(isl)
	var tiles: Array[Vector2i] = [Vector2i(1, 2), Vector2i(2, 3), Vector2i(3, 4), Vector2i(4, 5), Vector2i(5, 6)]
	var landings: Array[Vector2i] = [Vector2i(1, 1), Vector2i(2, 2), Vector2i(3, 3), Vector2i(4, 4), Vector2i(5, 5)]
	var treasure: Array[TreasureSite] = [_site(Vector2i(5, 7), Vector2i(5, 4), Vector2i(5, 5), 2),
		_site(Vector2i(9, 5), Vector2i(9, 4), Vector2i(9, 5), 0)]
	var h_islands: Array[int] = [2, 0]
	var h_docks: Array[Vector2i] = [Vector2i(13, 4), Vector2i(5, 6)]
	SiteWriter.write(m, SeededRandom.new(seed), tiles, landings, 2, treasure, h_islands, h_docks)
	return m


func _site(tile: Vector2i, access: Vector2i, beach: Vector2i, walk: int) -> TreasureSite:
	var s := TreasureSite.new()
	s.tile = tile
	s.access = access
	s.beach = beach
	s.walk_tiles = walk
	return s


func test_wrecks_get_sequential_ids_tiles_landings_and_bounded_contents() -> void:
	var m: SeaMap = _written(1)
	assert_eq(m.wrecks.size(), 5)
	for i: int in 5:
		assert_eq(m.wrecks[i].id, i)
		assert_between(m.wrecks[i].cargo.size(), SiteWriter.CARGO_MIN, SiteWriter.CARGO_MAX)
		assert_between(m.wrecks[i].gold, SiteWriter.GOLD_MIN, SiteWriter.GOLD_MAX)
	assert_eq(m.wrecks[3].tile, Vector2i(4, 5))
	assert_eq(m.wrecks[3].landing, Vector2i(4, 4))


func test_exactly_the_requested_number_of_wrecks_carry_map_pieces() -> void:
	for s: int in 10:
		var pieces: int = 0
		for w: WreckSite in _written(s).wrecks:
			pieces += 1 if w.map_piece else 0
		assert_eq(pieces, 2)


func test_treasure_spots_get_ids_and_keep_tile_access_beach_and_walk() -> void:
	var m: SeaMap = _written(1)
	assert_eq(m.treasure_spots.size(), 2)
	assert_eq(m.treasure_spots[0].id, 0)
	assert_eq(m.treasure_spots[0].tile, Vector2i(5, 7))
	assert_eq(m.treasure_spots[0].beach, Vector2i(5, 5))
	assert_eq(m.treasure_spots[0].walk_tiles, 2)
	assert_eq(m.treasure_spots[1].id, 1)
	assert_eq(m.treasure_spots[1].tile, Vector2i(9, 5))
	assert_eq(m.treasure_spots[1].access, Vector2i(9, 4))


func test_listed_islands_become_harbours_with_their_docks() -> void:
	var m: SeaMap = _written(1)
	assert_true(m.islands[2].harbour)
	assert_eq(m.islands[2].dock, Vector2i(13, 4))
	assert_true(m.islands[0].harbour)
	assert_eq(m.islands[0].dock, Vector2i(5, 6))
	assert_false(m.islands[1].harbour)


func test_same_seed_gives_same_contents() -> void:
	assert_eq(StateHash.of(_written(7).to_dict()), StateHash.of(_written(7).to_dict()))
