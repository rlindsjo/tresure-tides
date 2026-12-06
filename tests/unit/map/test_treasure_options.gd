extends GutTest


## Builds the map from rows, lists `island` as one island and returns
## [map, BeachScan (every sea cell open), TreasureOptions].
func _strip(rows: Array[String], island: Array[Vector2i]) -> Array:
	var m: SeaMap = MapFixtures.from_rows(rows)
	var isl := IslandSite.new()
	isl.tiles = island
	m.islands.append(isl)
	var open: Dictionary = {}
	for y: int in m.height:
		for x: int in m.width:
			if m.is_sailable(Vector2i(x, y)):
				open[Vector2i(x, y)] = true
	var scan: BeachScan = BeachScan.scan(m, open)
	return [m, scan, TreasureOptions.build(m, scan, LandPath.land_tiles(m))]


func test_treasure_landing_beach_is_the_nearest_free_one() -> void:
	var cells: Array[Vector2i] = []
	for x: int in range(1, 7):
		cells.append(Vector2i(x, 1))
	var s: Array = _strip(["........", ".#gggg#.", "........"] as Array[String], cells)
	var scan: BeachScan = s[1]
	var options: TreasureOptions = s[2]
	var at: int = options.tiles.find(Vector2i(4, 1))
	var beaches: Array = options.beaches[at]
	var none: Array[Vector2i] = []
	var k: int = TreasureOptions.nearest_free(beaches, scan, {}, none)
	assert_eq(scan.tiles[beaches[k]], Vector2i(6, 1), "2 steps beats 3")
	assert_eq(options.steps[at][k], 2)
	var taken: Dictionary = {scan.landings[beaches[k]]: true}
	k = TreasureOptions.nearest_free(beaches, scan, taken, none)
	assert_eq(scan.tiles[beaches[k]], Vector2i(1, 1), "the next free beach when the nearest is taken")
	var docks: Array[Vector2i] = [scan.landings[beaches[0]] + Vector2i(1, 0)]
	k = TreasureOptions.nearest_free(beaches, scan, {}, docks)
	assert_eq(scan.tiles[beaches[k]], Vector2i(1, 1), "a landing beside a dock is skipped")
	taken[scan.landings[beaches[1]]] = true
	assert_eq(TreasureOptions.nearest_free(beaches, scan, taken, none), -1)


func test_treasure_beach_ties_go_to_lowest_y_then_x() -> void:
	var cells: Array[Vector2i] = [Vector2i(1, 1), Vector2i(2, 1), Vector2i(3, 1)]
	var s: Array = _strip([".....", ".#g#.", "....."] as Array[String], cells)
	var scan: BeachScan = s[1]
	var options: TreasureOptions = s[2]
	var at: int = options.tiles.find(Vector2i(2, 1))
	assert_eq(options.steps[at], [1, 1])
	assert_eq(scan.tiles[options.beaches[at][0]], Vector2i(1, 1))


func test_treasure_beach_ties_on_different_rows_go_to_the_lower_y_even_with_larger_x() -> void:
	# Treasure (2,2); beach A (2,1) and beach B (1,2) are both 1 step away.
	var cells: Array[Vector2i] = [Vector2i(2, 1), Vector2i(1, 2), Vector2i(2, 2)]
	var s: Array = _strip(["....", "..#.", ".#g.", "...."] as Array[String], cells)
	var scan: BeachScan = s[1]
	var options: TreasureOptions = s[2]
	var at: int = options.tiles.find(Vector2i(2, 2))
	assert_eq(options.steps[at], [1, 1])
	assert_eq(scan.tiles[options.beaches[at][0]], Vector2i(2, 1), "y 1 beats y 2 although x 2 > 1")


func test_treasure_options_skip_tiles_beyond_the_max_walk() -> void:
	var cells: Array[Vector2i] = []
	var row: String = "#"
	for x: int in range(1, 12):
		cells.append(Vector2i(x, 1))
		row += "g"
	cells.append(Vector2i(0, 1))
	var far: String = ".".repeat(row.length())
	var s: Array = _strip([far, row, far] as Array[String], cells)
	var options: TreasureOptions = s[2]
	assert_true(options.tiles.has(Vector2i(MapRules.TREASURE_MAX_WALK, 1)))
	assert_false(options.tiles.has(Vector2i(MapRules.TREASURE_MAX_WALK + 1, 1)))
