extends GutTest


func _written(seed: int) -> SeaMap:
	var m: SeaMap = SeaMap.create(20, 20)
	for i: int in 3:
		var isl := IslandSite.new()
		isl.id = i
		isl.tiles = [Vector2i(5 + i * 4, 5)] as Array[Vector2i]
		m.islands.append(isl)
	var wrecks: Array[Vector2i] = [Vector2i(1, 1), Vector2i(2, 2), Vector2i(3, 3), Vector2i(4, 4), Vector2i(5, 3)]
	var t_tiles: Array[Vector2i] = [Vector2i(5, 5), Vector2i(9, 5)]
	var t_access: Array[Vector2i] = [Vector2i(5, 4), Vector2i(9, 4)]
	var h_islands: Array[int] = [2, 0]
	var h_docks: Array[Vector2i] = [Vector2i(13, 4), Vector2i(5, 6)]
	SiteWriter.write(m, SeededRandom.new(seed), wrecks, 2, t_tiles, t_access, h_islands, h_docks)
	return m


func test_wrecks_get_sequential_ids_tiles_and_bounded_contents() -> void:
	var m: SeaMap = _written(1)
	assert_eq(m.wrecks.size(), 5)
	for i: int in 5:
		assert_eq(m.wrecks[i].id, i)
		assert_between(m.wrecks[i].cargo.size(), SiteWriter.CARGO_MIN, SiteWriter.CARGO_MAX)
		assert_between(m.wrecks[i].gold, SiteWriter.GOLD_MIN, SiteWriter.GOLD_MAX)
	assert_eq(m.wrecks[3].tile, Vector2i(4, 4))


func test_exactly_the_requested_number_of_wrecks_carry_map_pieces() -> void:
	for s: int in 10:
		var pieces: int = 0
		for w: WreckSite in _written(s).wrecks:
			pieces += 1 if w.map_piece else 0
		assert_eq(pieces, 2)


func test_treasure_spots_copy_tile_and_access() -> void:
	var m: SeaMap = _written(1)
	assert_eq(m.treasure_spots.size(), 2)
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
