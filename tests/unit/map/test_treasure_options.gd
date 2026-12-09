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
	var walks: Array = options.steps[at]
	var pick: TreasureOptions.Pick = TreasureOptions.best_free(beaches, walks, scan, {}, none, true)
	assert_eq(scan.tiles[pick.beach], Vector2i(6, 1), "2 steps beats 3")
	assert_eq(walks[pick.position], 2)
	assert_eq(pick.cell, scan.stops[pick.beach][0])
	assert_eq(pick.boat, 1)
	var taken: Dictionary = {}
	for c: Vector2i in scan.stops[pick.beach]:
		taken[c] = true
	pick = TreasureOptions.best_free(beaches, walks, scan, taken, none, true)
	assert_eq(scan.tiles[pick.beach], Vector2i(1, 1), "the next free beach when the nearest has no free stop cell")
	var docks: Array[Vector2i] = [scan.landings[beaches[0]] + Vector2i(1, 0)]
	pick = TreasureOptions.best_free(beaches, walks, scan, {}, docks, true)
	assert_ne(pick.cell, scan.landings[beaches[0]], "a stop cell beside a dock is skipped")
	for c: Vector2i in scan.stops[beaches[1]]:
		taken[c] = true
	assert_null(TreasureOptions.best_free(beaches, walks, scan, taken, none, true))


func test_treasure_picks_beach_with_lowest_dig_ticks() -> void:
	# Both beaches are 1 land step from the X; the first has a stop cell 3 boat steps away,
	# the second 1 (then 4), so the beach with fewer total ticks wins.
	var cells: Array[Vector2i] = [Vector2i(1, 1), Vector2i(2, 1), Vector2i(3, 1)]
	var s: Array = _strip([".....", ".#g#.", "....."] as Array[String], cells)
	var scan: BeachScan = s[1]
	var options: TreasureOptions = s[2]
	var at: int = options.tiles.find(Vector2i(2, 1))
	var beaches: Array = options.beaches[at]
	var walks: Array = options.steps[at]
	# Make the first beach's only free stop cell three boat steps away.
	var far: int = beaches[0]
	scan.stops[far] = [Vector2i(0, 0)]
	scan.stop_boats[far] = [3]
	var near: int = beaches[1]
	var pick: TreasureOptions.Pick = TreasureOptions.best_free(beaches, walks, scan, {}, [] as Array[Vector2i], true)
	assert_eq(pick.beach, near, "equal walks: the shorter boat trip digs faster")
	scan.stop_boats[near] = [4]
	pick = TreasureOptions.best_free(beaches, walks, scan, {}, [] as Array[Vector2i], true)
	assert_eq(pick.beach, far, "the beach with fewer total ticks wins")
	assert_eq(pick.boat, 3)


func test_wood_beach_is_chosen_by_fetch_ticks() -> void:
	var cells: Array[Vector2i] = [Vector2i(1, 1), Vector2i(2, 1), Vector2i(3, 1)]
	var s: Array = _strip([".....", ".#g#.", "....."] as Array[String], cells)
	var scan: BeachScan = s[1]
	var options: TreasureOptions = s[2]
	var at: int = options.tiles.find(Vector2i(2, 1))
	var beaches: Array = options.beaches[at]
	scan.stop_boats[beaches[0]] = [4]
	scan.stop_boats[beaches[1]] = [1]
	var pick: TreasureOptions.Pick = TreasureOptions.best_free(beaches, options.steps[at], scan, {}, [] as Array[Vector2i], false)
	assert_eq(pick.beach, beaches[1])
	assert_eq(pick.boat, 1)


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
