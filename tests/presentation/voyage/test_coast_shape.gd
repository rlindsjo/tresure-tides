extends GutTest
## CoastShape: one closed outline per land mass, smooth and position-based.

const PX: float = float(ViewConstants.TILE_PX)


## Rows of chars: '.' sea, 's' sand.
func _map(rows: Array[String]) -> SeaMap:
	var m: SeaMap = SeaMap.create(rows[0].length(), rows.size())
	for y in rows.size():
		for x in rows[y].length():
			var kind: int = TileKind.Kind.SAND if rows[y][x] == "s" else TileKind.Kind.SEA
			m.set_kind(Vector2i(x, y), kind)
	return m


func test_single_cell_has_one_loop_of_its_four_corners() -> void:
	var loops: Array[PackedVector2Array] = CoastShape.loops(_map(["...", ".s.", "..."]))
	assert_eq(loops.size(), 1)
	assert_eq(loops[0].size(), 4)
	for corner: Vector2 in [Vector2(1, 1), Vector2(2, 1), Vector2(2, 2), Vector2(1, 2)]:
		assert_true(loops[0].has(corner), "corner %s" % corner)


func test_two_islands_have_two_loops() -> void:
	var loops: Array[PackedVector2Array] = CoastShape.loops(_map(["s...s", ".....", "s...s"]))
	assert_eq(loops.size(), 4)
	loops = CoastShape.loops(_map(["ss..s", ".....", "..sss"]))
	assert_eq(loops.size(), 3)


func test_land_on_the_map_edge_still_closes_its_loop() -> void:
	var loops: Array[PackedVector2Array] = CoastShape.loops(_map(["ss", "ss"]))
	assert_eq(loops.size(), 1)
	assert_eq(loops[0].size(), 4 + 4)


func test_lake_inside_an_island_is_not_a_loop() -> void:
	var loops: Array[PackedVector2Array] = CoastShape.loops(_map(["sss", "s.s", "sss"]))
	assert_eq(loops.size(), 1)
	assert_eq(loops[0].size(), 4 + 4 + 4 + 4 - 4)


func test_l_shape_loop_has_one_point_per_boundary_edge() -> void:
	var loops: Array[PackedVector2Array] = CoastShape.loops(_map(["....", ".ss.", ".s..", "...."]))
	assert_eq(loops.size(), 1)
	assert_eq(loops[0].size(), 8)


func test_wobble_is_position_based_and_only_pushes_outwards() -> void:
	for i in 50:
		var p := Vector2(float(i) * 0.37, float(i) * 0.91)
		var w: float = CoastShape.wobble_at(p)
		assert_eq(w, CoastShape.wobble_at(p), "same point, same push")
		assert_between(w, 0.0, CoastShape.WOBBLE_TILES)


func test_shape_covers_the_land_cells_and_only_fills_inner_corners() -> void:
	var m: SeaMap = _map(["......", ".sss..", ".sss..", ".s....", "......"])
	var loops: Array[PackedVector2Array] = CoastShape.loops(m)
	var shape: PackedVector2Array = CoastShape.shape(loops[0])
	for y in m.height:
		for x in m.width:
			var centre := (Vector2(x, y) + Vector2(0.5, 0.5)) * PX
			var is_land: bool = m.get_kind(Vector2i(x, y)) != TileKind.Kind.SEA
			if not is_land and _land_neighbours(m, Vector2i(x, y)) >= 2:
				continue
			assert_eq(Geometry2D.is_point_in_polygon(centre, shape), is_land, "cell %d,%d" % [x, y])


func _land_neighbours(m: SeaMap, cell: Vector2i) -> int:
	var n: int = 0
	for d: Vector2i in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
		if m.in_bounds(cell + d) and m.get_kind(cell + d) != TileKind.Kind.SEA:
			n += 1
	return n


func test_no_drawn_sand_under_water_that_ships_can_sail() -> void:
	# Seeds where the full corner filling used to cover a sailable cell.
	for seed_value: int in [43, 63, 80, 90, 91]:
		var m: SeaMap = MapGenerator.generate(seed_value, 4)
		var covered: Array[Vector2i] = []
		for outline: PackedVector2Array in CoastShape.shapes_for(m):
			for y in m.height:
				for x in m.width:
					if Passability.is_open(m, Vector2i(x, y)) and CoastShape.contains(
							outline, (Vector2(x, y) + Vector2(0.5, 0.5)) * PX):
						covered.append(Vector2i(x, y))
		assert_eq(covered, [] as Array[Vector2i], "seed %d" % seed_value)


func test_single_grass_cell_stays_about_one_tile_big() -> void:
	var m: SeaMap = _map([".....", ".sss.", ".sss.", ".sss.", "....."])
	m.set_kind(Vector2i(2, 2), TileKind.Kind.GRASS)
	var loops: Array[PackedVector2Array] = CoastShape.grass_loops(m)
	assert_eq(loops.size(), 1)
	for p: Vector2 in CoastShape.grass_shape(loops[0]):
		assert_lt(p.distance_to(Vector2(2.5, 2.5) * PX), 0.85 * PX, "point %s" % p)


func test_shape_stays_close_to_the_cell_edges() -> void:
	var loops: Array[PackedVector2Array] = CoastShape.loops(_map(["...", ".s.", "..."]))
	var shape: PackedVector2Array = CoastShape.shape(loops[0])
	var limit: float = (CoastShape.WOBBLE_TILES + CoastShape.GROW_TILES) * PX + 0.01
	for p: Vector2 in shape:
		var dx: float = maxf(maxf(PX - p.x, p.x - 2.0 * PX), 0.0)
		var dy: float = maxf(maxf(PX - p.y, p.y - 2.0 * PX), 0.0)
		assert_lt(Vector2(dx, dy).length(), limit, "point %s" % p)


func test_foliage_only_pushes_outwards_within_the_leaf_height() -> void:
	var square := PackedVector2Array([Vector2(0, 0), Vector2(128, 0), Vector2(128, 128), Vector2(0, 128)])
	var leafy: PackedVector2Array = CoastShape.foliage(square)
	assert_eq(leafy, CoastShape.foliage(square), "same outline, same leaves")
	var highest: float = 0.0
	for p: Vector2 in leafy:
		var out: float = maxf(maxf(-p.x, p.x - 128.0), maxf(-p.y, p.y - 128.0))
		assert_between(out, -0.01, CoastShape.LEAF_HEIGHT_PX + 0.01, "point %s" % p)
		highest = maxf(highest, out)
	assert_gt(highest, 2.0, "there are visible lobes")


func test_coast_tiles_are_the_sea_facing_pieces() -> void:
	for t: int in [1, 2, 3, 17, 19, 33, 34, 35, 4, 5, 20, 21]:
		assert_true(TerrainTiles.is_coast_tile(t), "tile %d" % t)
	for t: int in [68, 69, 7, 22, 23, 36, 6]:
		assert_false(TerrainTiles.is_coast_tile(t), "tile %d" % t)
