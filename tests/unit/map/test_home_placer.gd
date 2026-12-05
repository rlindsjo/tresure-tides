extends GutTest


func _place(captains: int, seed: int) -> Array:
	var size: Vector2i = SeaMap.size_for(captains)
	var m: SeaMap = SeaMap.create(size.x, size.y)
	m.captain_count = captains
	var blocked: PackedByteArray = HomePlacer.place(m, SeededRandom.new(seed))
	return [m, blocked]


func test_one_dock_per_captain_in_slot_order() -> void:
	var m: SeaMap = _place(3, 1)[0]
	assert_eq(m.home_docks.size(), 3)
	assert_true(m.home_docks[0].x < 24 and m.home_docks[0].y < 15, "slot 0 top-left")
	assert_true(m.home_docks[1].x >= 24 and m.home_docks[1].y < 15, "slot 1 top-right")
	assert_true(m.home_docks[2].x >= 24 and m.home_docks[2].y >= 15, "slot 2 bottom-right")


func test_docks_are_four_to_six_tiles_from_their_edges() -> void:
	for s: int in 20:
		var m: SeaMap = _place(4, s)[0]
		for d: Vector2i in m.home_docks:
			var ex: int = mini(d.x, m.width - 1 - d.x)
			var ey: int = mini(d.y, m.height - 1 - d.y)
			assert_between(ex, HomePlacer.EDGE_OFFSET_MIN, HomePlacer.EDGE_OFFSET_MAX)
			assert_between(ey, HomePlacer.EDGE_OFFSET_MIN, HomePlacer.EDGE_OFFSET_MAX)


func test_dock_is_sea_with_an_orthogonal_islet_tile_and_open_water_beyond() -> void:
	for s: int in 20:
		var m: SeaMap = _place(4, s)[0]
		for d: Vector2i in m.home_docks:
			assert_true(m.is_sailable(d))
			var land: int = 0
			var sea: int = 0
			for o: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
				if m.is_sailable(d + o):
					sea += 1
				else:
					land += 1
			assert_gte(land, 1)
			assert_gte(sea, 2, "dock keeps open sea")


func test_islet_has_three_to_five_land_tiles_in_each_corner() -> void:
	var m: SeaMap = _place(4, 3)[0]
	for d: Vector2i in m.home_docks:
		var count: int = 0
		for y: int in range(d.y - 6, d.y + 7):
			for x: int in range(d.x - 6, d.x + 7):
				if m.in_bounds(Vector2i(x, y)) and not m.is_sailable(Vector2i(x, y)):
					count += 1
		assert_between(count, HomePlacer.ISLET_SIZE_MIN, HomePlacer.ISLET_SIZE_MAX)


func test_blocked_mask_covers_edge_margin_home_waters_and_islets() -> void:
	var r: Array = _place(4, 2)
	var m: SeaMap = r[0]
	var blocked: PackedByteArray = r[1]
	assert_eq(blocked[0], 1)
	assert_eq(blocked[(m.height - 1) * m.width + m.width - 1], 1)
	for d: Vector2i in m.home_docks:
		assert_eq(blocked[d.y * m.width + d.x], 1)
		assert_eq(blocked[(d.y + HomePlacer.HOME_RADIUS) * m.width + d.x] if d.y + HomePlacer.HOME_RADIUS < m.height else 1, 1)
	assert_eq(blocked[20 * m.width + 32], 0, "map centre is free")


func test_placement_is_deterministic() -> void:
	var a: SeaMap = _place(4, 9)[0]
	var b: SeaMap = _place(4, 9)[0]
	assert_eq(StateHash.of(a.to_dict()), StateHash.of(b.to_dict()))


func test_islands_never_touch_a_home_islet() -> void:
	for s: int in range(1, 61):
		var size: Vector2i = SeaMap.size_for(4)
		var m: SeaMap = SeaMap.create(size.x, size.y)
		m.captain_count = 4
		var rng := SeededRandom.new(s)
		var blocked: PackedByteArray = HomePlacer.place(m, rng)
		var islet_tiles: Array[Vector2i] = []
		for y: int in m.height:
			for x: int in m.width:
				if not m.is_sailable(Vector2i(x, y)):
					islet_tiles.append(Vector2i(x, y))
		assert_true(IslandPlacer.place(m, rng, blocked))
		for isl: IslandSite in m.islands:
			for t: Vector2i in isl.tiles:
				for e: Vector2i in islet_tiles:
					assert_gt(maxi(absi(t.x - e.x), absi(t.y - e.y)), 1, "seed %d: island %d touches islet" % [s, isl.id])


func test_islet_cells_and_their_surround_are_blocked() -> void:
	var r: Array = _place(4, 12)
	var m: SeaMap = r[0]
	var blocked: PackedByteArray = r[1]
	for y: int in m.height:
		for x: int in m.width:
			if not m.is_sailable(Vector2i(x, y)):
				assert_eq(blocked[y * m.width + x], 1)
