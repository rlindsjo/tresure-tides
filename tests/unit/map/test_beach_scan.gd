extends GutTest


func _open(m: SeaMap, only: Array[Vector2i] = []) -> Dictionary:
	var open: Dictionary = {}
	for y: int in m.height:
		for x: int in m.width:
			var c := Vector2i(x, y)
			if m.is_sailable(c) and (only.is_empty() or only.has(c)):
				open[c] = true
	return open


func _with_island(rows: Array[String], tiles: Array[Vector2i]) -> SeaMap:
	var m: SeaMap = MapFixtures.from_rows(rows)
	var isl := IslandSite.new()
	isl.tiles = tiles
	m.islands.append(isl)
	return m


func test_landing_is_north_when_sea_lies_north_and_east() -> void:
	var m: SeaMap = _with_island(["...", ".#.", "..."] as Array[String], [Vector2i(1, 1)] as Array[Vector2i])
	var scan: BeachScan = BeachScan.scan(m, _open(m))
	assert_eq(scan.tiles, [Vector2i(1, 1)] as Array[Vector2i])
	assert_eq(scan.landings, [Vector2i(1, 0)] as Array[Vector2i])


func test_landing_is_east_when_sea_lies_east_and_west_only() -> void:
	var m: SeaMap = _with_island(["...", ".#.", "..."] as Array[String], [Vector2i(1, 1)] as Array[Vector2i])
	var open_cells: Array[Vector2i] = [Vector2i(0, 1), Vector2i(2, 1)]
	var scan: BeachScan = BeachScan.scan(m, _open(m, open_cells))
	assert_eq(scan.landings, [Vector2i(2, 1)] as Array[Vector2i])


func test_landing_is_south_before_west() -> void:
	var m: SeaMap = _with_island(["...", ".#.", "..."] as Array[String], [Vector2i(1, 1)] as Array[Vector2i])
	var open_cells: Array[Vector2i] = [Vector2i(0, 1), Vector2i(1, 2)]
	assert_eq(BeachScan.scan(m, _open(m, open_cells)).landings, [Vector2i(1, 2)] as Array[Vector2i])


func test_home_island_sand_is_never_scanned() -> void:
	var m: SeaMap = _with_island(["....", ".#.#", "...."] as Array[String], [Vector2i(1, 1)] as Array[Vector2i])
	var scan: BeachScan = BeachScan.scan(m, _open(m))  # (3,1) is sand but in no listed island
	assert_eq(scan.tiles, [Vector2i(1, 1)] as Array[Vector2i])


func test_grass_and_sand_without_open_sea_are_not_beaches() -> void:
	var m: SeaMap = _with_island(["....", ".g#.", "...."] as Array[String],
			[Vector2i(1, 1), Vector2i(2, 1)] as Array[Vector2i])
	var none: Array[Vector2i] = [Vector2i(0, 0)]
	assert_true(BeachScan.scan(m, _open(m, none)).tiles.is_empty(), "no open neighbour")
	assert_eq(BeachScan.scan(m, _open(m)).tiles, [Vector2i(2, 1)] as Array[Vector2i], "grass is not a beach")
