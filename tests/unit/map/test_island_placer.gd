extends GutTest

const W: int = 48
const H: int = 30


func _open_mask() -> PackedByteArray:
	var b: PackedByteArray = PackedByteArray()
	b.resize(W * H)
	return b


func test_places_between_10_and_16_islands_with_sequential_ids() -> void:
	var m: SeaMap = SeaMap.create(W, H)
	assert_true(IslandPlacer.place(m, SeededRandom.new(1), _open_mask()))
	assert_between(m.islands.size(), MapRules.ISLANDS_MIN, MapRules.ISLANDS_MAX)
	for i: int in m.islands.size():
		assert_eq(m.islands[i].id, i)
		assert_false(m.islands[i].harbour)


func test_blocked_cells_never_become_land() -> void:
	var blocked: PackedByteArray = _open_mask()
	for y: int in H:
		for x: int in range(0, 10):
			blocked[y * W + x] = 1
	var m: SeaMap = SeaMap.create(W, H)
	assert_true(IslandPlacer.place(m, SeededRandom.new(4), blocked))
	for isl: IslandSite in m.islands:
		for t: Vector2i in isl.tiles:
			assert_gte(t.x, 10)


func test_fails_when_there_is_no_room() -> void:
	var blocked: PackedByteArray = _open_mask()
	blocked.fill(1)
	var m: SeaMap = SeaMap.create(W, H)
	assert_false(IslandPlacer.place(m, SeededRandom.new(1), blocked))


func test_block_around_marks_a_chebyshev_ring() -> void:
	var blocked: PackedByteArray = _open_mask()
	var cells: Array[Vector2i] = [Vector2i(5, 5)]
	IslandPlacer.block_around(blocked, W, H, cells, 1)
	assert_eq(blocked[4 * W + 4], 1)
	assert_eq(blocked[6 * W + 6], 1)
	assert_eq(blocked[7 * W + 5], 0)
	IslandPlacer.block_around(blocked, W, H, [Vector2i(0, 0)] as Array[Vector2i], 1)  # edge: no overflow
	assert_eq(blocked[1 * W + 1], 1)


func test_islands_keep_the_island_gap_between_them() -> void:
	for s: int in 5:
		var m: SeaMap = SeaMap.create(W, H)
		IslandPlacer.place(m, SeededRandom.new(s), _open_mask())
		var gap: int = MapRules.ISLAND_GAP
		for a: IslandSite in m.islands:
			for b: IslandSite in m.islands:
				if a.id >= b.id:
					continue
				for ta: Vector2i in a.tiles:
					for tb: Vector2i in b.tiles:
						assert_gt(maxi(absi(ta.x - tb.x), absi(ta.y - tb.y)), gap, "seed %d islands %d and %d" % [s, a.id, b.id])


func _island(m: SeaMap, cell: Vector2i) -> void:
	var isl := IslandSite.new()
	isl.id = m.islands.size()
	isl.tiles = [cell] as Array[Vector2i]
	m.set_kind(cell, TileKind.Kind.SAND)
	m.islands.append(isl)


func test_island_with_no_legal_stop_cell_is_removed() -> void:
	var m: SeaMap = SeaMap.create(W, H)
	m.home_docks = [Vector2i(5, 5)] as Array[Vector2i]
	for i: int in 11:
		_island(m, Vector2i(10 + i * 3, 12))
	# Island 5 sits in a closed rock pocket: nothing around it is open or reachable.
	var pocket: Vector2i = m.islands[5].tiles[0]
	for dy: int in range(-2, 3):
		for dx: int in range(-2, 3):
			if maxi(absi(dx), absi(dy)) == 2 and m.get_kind(pocket + Vector2i(dx, dy)) == TileKind.Kind.SEA:
				m.set_kind(pocket + Vector2i(dx, dy), TileKind.Kind.ROCK)
	var field: DistanceField = DistanceField.from(m, m.home_docks[0])
	assert_true(IslandPlacer.remove_without_stop(m, field))
	assert_eq(m.islands.size(), 10)
	for i: int in m.islands.size():
		assert_eq(m.islands[i].id, i, "ids are renumbered")
	assert_eq(m.get_kind(pocket), TileKind.Kind.SEA, "the island is repainted as sea")


func test_removing_islands_below_the_minimum_fails() -> void:
	var m: SeaMap = SeaMap.create(W, H)
	m.home_docks = [Vector2i(5, 5)] as Array[Vector2i]
	for i: int in MapRules.ISLANDS_MIN:
		_island(m, Vector2i(10 + i * 3, 12))
	var pocket: Vector2i = m.islands[0].tiles[0]
	for dy: int in range(-2, 3):
		for dx: int in range(-2, 3):
			if maxi(absi(dx), absi(dy)) == 2:
				m.set_kind(pocket + Vector2i(dx, dy), TileKind.Kind.ROCK)
	assert_false(IslandPlacer.remove_without_stop(m, DistanceField.from(m, m.home_docks[0])))
