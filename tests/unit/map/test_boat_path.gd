extends GutTest


## 13 wide sea with a sand tile at (11,4) and a 2 wide channel (rows 4 and 5)
## running in from the west between rock walls (x 9 to 12 on rows 3 and 6).
func _channel() -> SeaMap:
	return MapFixtures.from_rows([".............", ".............", ".............",
		".........rrrr", "...........#r", "...........rr", ".........rrrr",
		".............", ".............", "............."] as Array[String])


func test_boat_path_is_shortest_and_deterministic() -> void:
	var m: SeaMap = SeaMap.create(11, 11)
	m.set_kind(Vector2i(5, 5), TileKind.Kind.SAND)
	var a: Array[Vector2i] = BoatPath.find(m, Vector2i(5, 2), Vector2i(5, 5))
	var b: Array[Vector2i] = BoatPath.find(m, Vector2i(5, 2), Vector2i(5, 5))
	assert_eq(a, b)
	assert_eq(a, [Vector2i(5, 2), Vector2i(5, 3), Vector2i(5, 4)] as Array[Vector2i])
	assert_eq(BoatPath.tiles(m, Vector2i(5, 2), Vector2i(5, 5)), 2)
	# Two shore cells at equal distance: the N, E, S, W search order decides, the same way every time.
	var from_east: Array[Vector2i] = BoatPath.find(m, Vector2i(8, 4), Vector2i(5, 5))
	assert_eq(from_east.size() - 1, BoatPath.tiles(m, Vector2i(8, 4), Vector2i(5, 5)))
	assert_true(from_east[from_east.size() - 1] in [Vector2i(5, 4), Vector2i(6, 5)], "one of the two tied shore cells")
	assert_eq(from_east, BoatPath.find(m, Vector2i(8, 4), Vector2i(5, 5)), "the same tie-break every time")


func test_boat_path_runs_up_a_narrow_channel() -> void:
	var m: SeaMap = _channel()
	var path: Array[Vector2i] = BoatPath.find(m, Vector2i(7, 4), Vector2i(11, 4))
	assert_eq(path, [Vector2i(7, 4), Vector2i(8, 4), Vector2i(9, 4), Vector2i(10, 4)] as Array[Vector2i])
	assert_eq(BoatPath.tiles(m, Vector2i(7, 4), Vector2i(11, 4)), 3)
	for c: Vector2i in path:
		assert_true(m.is_sailable(c), "sea cells only, open or not")


func test_boat_path_from_a_shore_cell_is_one_cell_and_zero_steps() -> void:
	var m: SeaMap = _channel()
	assert_eq(BoatPath.find(m, Vector2i(10, 4), Vector2i(11, 4)), [Vector2i(10, 4)] as Array[Vector2i])
	assert_eq(BoatPath.tiles(m, Vector2i(10, 4), Vector2i(11, 4)), 0)


func test_boat_path_is_empty_and_minus_one_when_there_is_no_route() -> void:
	var m: SeaMap = _channel()
	assert_true(BoatPath.find(m, Vector2i(11, 4), Vector2i(11, 4)).is_empty(), "start on land")
	var walled: SeaMap = SeaMap.create(9, 9)
	walled.set_kind(Vector2i(4, 4), TileKind.Kind.SAND)
	for c: Vector2i in [Vector2i(4, 3), Vector2i(3, 4), Vector2i(5, 4), Vector2i(4, 5)]:
		walled.set_kind(c, TileKind.Kind.ROCK)
	assert_eq(BoatPath.tiles(walled, Vector2i(0, 0), Vector2i(4, 4)), -1)


func test_shore_cells_are_the_sea_cells_orthogonally_beside_the_tile_in_n_e_s_w_order() -> void:
	var m: SeaMap = SeaMap.create(9, 9)
	m.set_kind(Vector2i(4, 4), TileKind.Kind.SAND)
	m.set_kind(Vector2i(5, 4), TileKind.Kind.SAND)
	assert_eq(BoatPath.shore_cells(m, Vector2i(4, 4)), [Vector2i(4, 3), Vector2i(4, 5), Vector2i(3, 4)] as Array[Vector2i])
