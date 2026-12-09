extends GutTest


func _sea(w: int, h: int) -> SeaMap:
	return SeaMap.create(w, h)


func test_open_for_sea_and_closed_for_land_and_off_map() -> void:
	var m: SeaMap = _sea(9, 9)
	m.set_kind(Vector2i(4, 4), TileKind.Kind.SAND)
	assert_true(Passability.is_open(m, Vector2i(0, 0)))
	assert_false(Passability.is_open(m, Vector2i(4, 4)))
	assert_false(Passability.is_open(m, Vector2i(-1, 0)))
	assert_false(Passability.is_open(m, Vector2i(9, 4)))
	assert_false(Passability.is_open(m, Vector2i(0, 9)))


func test_open_needs_all_eight_neighbours_sea() -> void:
	var m: SeaMap = _sea(9, 9)
	m.set_kind(Vector2i(4, 4), TileKind.Kind.ROCK)
	for d: Vector2i in [Vector2i(-1, -1), Vector2i(0, -1), Vector2i(1, -1), Vector2i(-1, 0),
			Vector2i(1, 0), Vector2i(-1, 1), Vector2i(0, 1), Vector2i(1, 1)]:
		assert_false(Passability.is_open(m, Vector2i(4, 4) + d), "beside land at %s" % d)
	assert_true(Passability.is_open(m, Vector2i(2, 4)), "two tiles from land")
	assert_true(Passability.is_open(m, Vector2i(6, 6)))
	assert_true(Passability.is_open(m, Vector2i(4, 2)))


func test_map_edge_counts_as_water() -> void:
	var m: SeaMap = _sea(9, 9)
	assert_true(Passability.is_open(m, Vector2i(0, 0)))
	assert_true(Passability.is_open(m, Vector2i(8, 4)))
	m.set_kind(Vector2i(2, 0), TileKind.Kind.SAND)
	assert_false(Passability.is_open(m, Vector2i(1, 0)))
	assert_true(Passability.is_open(m, Vector2i(0, 0)), "land two cells in from the corner leaves the corner open")


func test_dock_cell_is_open_even_beside_land() -> void:
	var m: SeaMap = _sea(9, 9)
	m.set_kind(Vector2i(4, 4), TileKind.Kind.SAND)
	assert_false(Passability.is_open(m, Vector2i(4, 5)))
	m.home_docks = [Vector2i(4, 5)] as Array[Vector2i]
	assert_true(Passability.is_open(m, Vector2i(4, 5)), "home dock")
	var isl := IslandSite.new()
	isl.tiles = [Vector2i(4, 4)] as Array[Vector2i]
	isl.harbour = true
	isl.dock = Vector2i(5, 4)
	m.islands.append(isl)
	assert_true(Passability.is_open(m, Vector2i(5, 4)), "harbour dock")
	isl.harbour = false
	assert_false(Passability.is_open(m, Vector2i(5, 4)), "the dock of a plain island is not a dock")


func test_a_dock_on_land_is_not_open() -> void:
	var m: SeaMap = _sea(9, 9)
	m.set_kind(Vector2i(4, 4), TileKind.Kind.SAND)
	m.home_docks = [Vector2i(4, 4)] as Array[Vector2i]
	assert_false(Passability.is_open(m, Vector2i(4, 4)))


func test_channel_of_two_is_closed_and_of_three_is_open_in_the_middle() -> void:
	# Land rows y <= 3 and y >= 6 (or >= 7) leave a channel between them.
	var two: SeaMap = _sea(12, 12)
	var three: SeaMap = _sea(12, 12)
	for x: int in 12:
		for y: int in 12:
			if y <= 3 or y >= 6:
				two.set_kind(Vector2i(x, y), TileKind.Kind.ROCK)
			if y <= 3 or y >= 7:
				three.set_kind(Vector2i(x, y), TileKind.Kind.ROCK)
	for x: int in range(2, 10):
		assert_false(Passability.is_open(two, Vector2i(x, 4)), "two wide: row 4 at %d" % x)
		assert_false(Passability.is_open(two, Vector2i(x, 5)), "two wide: row 5 at %d" % x)
		assert_false(Passability.is_open(three, Vector2i(x, 4)), "three wide: row 4 at %d" % x)
		assert_true(Passability.is_open(three, Vector2i(x, 5)), "three wide: the middle lane at %d" % x)
		assert_false(Passability.is_open(three, Vector2i(x, 6)), "three wide: row 6 at %d" % x)


func test_pier_cells_are_closed_but_the_dock_at_their_end_is_open() -> void:
	var m: SeaMap = _sea(15, 15)
	m.set_kind(Vector2i(7, 7), TileKind.Kind.SAND)
	assert_true(Passability.is_open(m, Vector2i(7, 3)), "open before the pier exists")
	assert_true(Passability.is_open(m, Vector2i(7, 4)))
	m.home_docks = [Vector2i(7, 4)] as Array[Vector2i]
	m.home_piers = [[Vector2i(7, 6), Vector2i(7, 5)] as Array[Vector2i]]
	assert_false(Passability.is_open(m, Vector2i(7, 5)), "pier cell")
	assert_true(Passability.is_open(m, Vector2i(7, 4)), "dock")
	var isl := IslandSite.new()
	isl.tiles = [Vector2i(7, 7)] as Array[Vector2i]
	isl.harbour = true
	isl.dock = Vector2i(10, 7)
	isl.pier = [Vector2i(8, 7), Vector2i(9, 7)] as Array[Vector2i]
	m.islands.append(isl)
	assert_false(Passability.is_open(m, Vector2i(9, 7)), "harbour pier cell")
	assert_true(Passability.is_open(m, Vector2i(10, 7)), "harbour dock")


func test_approach_cells_are_open_orthogonal_neighbours_of_a_dock() -> void:
	var m: SeaMap = _sea(9, 9)
	m.set_kind(Vector2i(4, 4), TileKind.Kind.SAND)
	m.home_docks = [Vector2i(4, 5)] as Array[Vector2i]
	assert_eq(Passability.approach_cells(m, Vector2i(4, 5)), [Vector2i(4, 6)] as Array[Vector2i])
	var none: Array[Vector2i] = []
	assert_true(Passability.approach_cells(m, Vector2i(4, 3), none).has(Vector2i(4, 2)))
	assert_false(Passability.approach_cells(m, Vector2i(4, 3), [Vector2i(4, 2)] as Array[Vector2i]).has(Vector2i(4, 2)),
			"a cell of the dock's own pier is no approach")


func test_open_mask_matches_is_open_on_every_cell() -> void:
	var m: SeaMap = MapGenerator.generate(7, 3)
	var mask: PackedByteArray = Passability.open_mask(m)
	var mismatches: int = 0
	for y: int in m.height:
		for x: int in m.width:
			if (mask[y * m.width + x] == 1) != Passability.is_open(m, Vector2i(x, y)):
				mismatches += 1
	assert_eq(mismatches, 0)


func test_nav_grid_and_passability_agree_on_every_cell_of_a_generated_map() -> void:
	var m: SeaMap = MapGenerator.generate(3, 4)
	assert_not_null(m)
	var nav := NavGrid.new(m)
	var mismatches: int = 0
	for y: int in range(-1, m.height + 1):
		for x: int in range(-1, m.width + 1):
			var cell := Vector2i(x, y)
			if nav.is_sailable(cell) != Passability.is_open(m, cell):
				mismatches += 1
	assert_eq(mismatches, 0)
