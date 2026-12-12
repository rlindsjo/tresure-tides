extends GutTest


## Every open cell of the map (Passability), or only those in `only`.
func _open(m: SeaMap, only: Array[Vector2i] = []) -> Dictionary:
	var open: Dictionary = {}
	for y: int in m.height:
		for x: int in m.width:
			var c := Vector2i(x, y)
			if Passability.is_open(m, c) and (only.is_empty() or only.has(c)):
				open[c] = true
	return open


func _with_island(rows: Array[String], tiles: Array[Vector2i]) -> SeaMap:
	var m: SeaMap = MapFixtures.from_rows(rows)
	var isl := IslandSite.new()
	isl.tiles = tiles
	m.islands.append(isl)
	return m


func _blank(w: int, h: int) -> Array[String]:
	var rows: Array[String] = []
	for _y: int in h:
		rows.append(".".repeat(w))
	return rows


## A 1x1 sand island at (6,6) in a 13x13 sea.
func _single() -> SeaMap:
	var rows: Array[String] = _blank(13, 13)
	rows[6] = "......#......"
	return _with_island(rows, [Vector2i(6, 6)] as Array[Vector2i])


func test_stop_cell_is_open_with_lowest_boat_tiles_and_ties_lowest_y_then_x() -> void:
	var m: SeaMap = _single()
	var scan: BeachScan = BeachScan.scan(m, _open(m))
	assert_eq(scan.tiles, [Vector2i(6, 6)] as Array[Vector2i])
	# The shore cells touch land so they are closed; one boat step further the cells are open.
	assert_false(Passability.is_open(m, Vector2i(6, 5)))
	assert_eq(scan.boats, [1] as Array[int])
	assert_eq(scan.landings, [Vector2i(6, 4)] as Array[Vector2i], "ties: lowest y, then lowest x")
	var cells: Array = scan.stops[0]
	assert_eq(cells[1], Vector2i(4, 6), "then the next row")
	assert_true(Passability.is_open(m, cells[0]))
	assert_eq(BoatPath.tiles(m, scan.landings[0], scan.tiles[0]), 1)


func test_stop_cells_are_ordered_by_boat_steps_then_y_then_x() -> void:
	var m: SeaMap = _single()
	var scan: BeachScan = BeachScan.scan(m, _open(m))
	var cells: Array = scan.stops[0]
	var steps: Array = scan.stop_boats[0]
	for i: int in range(1, cells.size()):
		var a: Vector2i = cells[i - 1]
		var b: Vector2i = cells[i]
		assert_true(steps[i - 1] < steps[i] or (steps[i - 1] == steps[i]
				and (a.y < b.y or (a.y == b.y and a.x < b.x))), "order at %d" % i)


func test_stop_cell_beyond_max_boat_tiles_is_not_legal() -> void:
	var m: SeaMap = _single()
	var far: Array[Vector2i] = [Vector2i(6, 0)]  # 5 boat steps from the beach
	assert_true(BeachScan.scan(m, _open(m, far)).tiles.is_empty())
	var near: Array[Vector2i] = [Vector2i(6, 1)]  # 4 boat steps
	var scan: BeachScan = BeachScan.scan(m, _open(m, near))
	assert_eq(scan.boats, [MapRules.MAX_BOAT_TILES] as Array[int])


func test_wreck_beside_a_narrow_channel_gets_stop_cell_in_the_open_sea() -> void:
	# A 2 wide channel (rows 4 and 5) runs in from the open sea on the left to
	# the beach tile (11,4): ships cannot enter it, so the boat rows up it.
	var rows: Array[String] = [".............", ".............", ".............",
		".........rrrr", "...........#r", "...........rr", ".........rrrr",
		".............", ".............", "............."]
	var m: SeaMap = MapFixtures.from_rows(rows)
	var isl := IslandSite.new()
	for y: int in m.height:
		for x: int in m.width:
			if m.get_kind(Vector2i(x, y)) != TileKind.Kind.SEA:
				isl.tiles.append(Vector2i(x, y))
	m.islands.append(isl)
	var scan: BeachScan = BeachScan.scan(m, _open(m))
	assert_eq(scan.tiles, [Vector2i(11, 4)] as Array[Vector2i], "only the sand tile is a beach")
	assert_false(Passability.is_open(m, Vector2i(10, 4)), "the shore cell is closed")
	assert_false(Passability.is_open(m, Vector2i(8, 4)), "the channel is closed")
	assert_eq(scan.landings[0], Vector2i(7, 4), "the open sea at the channel mouth")
	assert_eq(scan.boats[0], 3, "rowed up the channel")
	assert_eq(BoatPath.tiles(m, scan.landings[0], Vector2i(11, 4)), 3)


func test_distinct_stops_counts_shared_cells_once() -> void:
	var m: SeaMap = _single()
	var scan: BeachScan = BeachScan.scan(m, _open(m))
	assert_eq(scan.distinct_stops(), scan.stops[0].size())
	var two: SeaMap = _with_island(_blank(11, 11), [Vector2i(5, 5), Vector2i(6, 5)] as Array[Vector2i])
	two.set_kind(Vector2i(5, 5), TileKind.Kind.SAND)
	two.set_kind(Vector2i(6, 5), TileKind.Kind.SAND)
	var both: BeachScan = BeachScan.scan(two, _open(two))
	assert_eq(both.tiles.size(), 2)
	assert_lt(both.distinct_stops(), both.stops[0].size() + both.stops[1].size(), "beaches share stop cells")


func test_home_island_sand_is_never_scanned() -> void:
	var rows: Array[String] = _blank(11, 11)
	rows[5] = ".....#.#..."
	var m: SeaMap = _with_island(rows, [Vector2i(5, 5)] as Array[Vector2i])
	var scan: BeachScan = BeachScan.scan(m, _open(m))  # (7,5) is sand but in no listed island
	assert_eq(scan.tiles, [Vector2i(5, 5)] as Array[Vector2i])


func test_grass_and_sand_without_a_legal_stop_are_not_beaches() -> void:
	var rows: Array[String] = _blank(11, 11)
	rows[5] = ".....g#...."
	var m: SeaMap = _with_island(rows, [Vector2i(5, 5), Vector2i(6, 5)] as Array[Vector2i])
	var none: Array[Vector2i] = [Vector2i(0, 0)]
	assert_true(BeachScan.scan(m, _open(m, none)).tiles.is_empty(), "no legal stop cell")
	assert_eq(BeachScan.scan(m, _open(m)).tiles, [Vector2i(6, 5)] as Array[Vector2i], "grass is not a beach")


func test_dock_cells_are_never_stop_cells() -> void:
	var m: SeaMap = _single()
	m.home_docks.append(Vector2i(6, 4))
	var scan: BeachScan = BeachScan.scan(m, _open(m))
	assert_false(scan.stops[0].has(Vector2i(6, 4)))


func test_free_index_skips_taken_and_cells_beside_docks() -> void:
	var m: SeaMap = _single()
	var scan: BeachScan = BeachScan.scan(m, _open(m))
	var none: Array[Vector2i] = []
	assert_eq(scan.free_index(0, {}, none), 0)
	var taken: Dictionary = {scan.landings[0]: true}
	var second: int = scan.free_index(0, taken, none)
	assert_eq(second, 1)
	var docks: Array[Vector2i] = [scan.stops[0][0] + Vector2i(0, -1)]
	assert_eq(scan.free_index(0, {}, docks), 1, "within 1 of a dock is skipped")
	var all: Dictionary = {}
	for c: Vector2i in scan.stops[0]:
		all[c] = true
	assert_eq(scan.free_index(0, all, none), -1)
	assert_eq(scan.free_index(0, {}, none, {scan.stops[0][2]: true}), 2, "only legal cells count")


func test_legal_stops_are_open_reachable_outside_home_waters_and_inside_the_edge_ring() -> void:
	var m: SeaMap = SeaMap.create(30, 20)
	m.home_docks.append(Vector2i(3, 3))
	m.set_kind(Vector2i(20, 10), TileKind.Kind.SAND)
	var reach: DistanceField = DistanceField.from(m, Vector2i(3, 3))
	var legal: Dictionary = BeachScan.legal_stops(m, reach)
	assert_false(legal.has(Vector2i(3, 3)), "dock")
	assert_false(legal.has(Vector2i(5, 5)), "home waters")
	assert_false(legal.has(Vector2i(0, 10)), "edge ring")
	assert_false(legal.has(Vector2i(21, 10)), "beside land")
	assert_true(legal.has(Vector2i(10, 10)))
