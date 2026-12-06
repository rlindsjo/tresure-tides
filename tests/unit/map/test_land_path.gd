extends GutTest

## '#' sand, 'g' grass, 'r' rock, '.' sea. One island holds every land tile
## unless a test splits it.
func _map(rows: Array[String], split_at_x: int = -1) -> SeaMap:
	var m: SeaMap = MapFixtures.from_rows(rows)
	var west := IslandSite.new()
	var east := IslandSite.new()
	for y: int in m.height:
		for x: int in m.width:
			var c := Vector2i(x, y)
			if m.is_sailable(c):
				continue
			(east if split_at_x >= 0 and x >= split_at_x else west).tiles.append(c)
	m.islands.append(west)
	if not east.tiles.is_empty():
		m.islands.append(east)
	return m


func test_land_path_avoids_rock_and_sea() -> void:
	var m: SeaMap = _map([
		"#ggg#",
		"rrrg.",
		"#ggg#"] as Array[String])
	var path: Array[Vector2i] = LandPath.find(m, Vector2i(0, 0), Vector2i(0, 2))
	assert_eq(path.size(), 9, "around the rock row: 8 steps")
	for c: Vector2i in path:
		assert_ne(m.get_kind(c), TileKind.Kind.ROCK)
		assert_ne(m.get_kind(c), TileKind.Kind.SEA)
	assert_eq(path[0], Vector2i(0, 0))
	assert_eq(path[path.size() - 1], Vector2i(0, 2))
	for i: int in range(1, path.size()):
		assert_eq((path[i] - path[i - 1]).abs().x + (path[i] - path[i - 1]).abs().y, 1)


func test_land_path_is_deterministic_and_empty_when_unreachable() -> void:
	var m: SeaMap = _map(["#g.g#"] as Array[String])
	assert_true(LandPath.find(m, Vector2i(0, 0), Vector2i(4, 0)).is_empty(), "sea between")
	assert_eq(LandPath.walk_tiles(m, Vector2i(0, 0), Vector2i(4, 0)), -1)
	var open: SeaMap = _map(["#ggg", "gggg"] as Array[String])
	var a: Array[Vector2i] = LandPath.find(open, Vector2i(0, 0), Vector2i(3, 1))
	var b: Array[Vector2i] = LandPath.find(open, Vector2i(0, 0), Vector2i(3, 1))
	assert_eq(a, b)
	assert_eq(a[1], Vector2i(1, 0), "ties go east before south (N, E, S, W)")


func test_walk_tiles_is_zero_on_the_beach_tile_itself() -> void:
	var m: SeaMap = _map(["#g"] as Array[String])
	assert_eq(LandPath.walk_tiles(m, Vector2i(0, 0), Vector2i(0, 0)), 0)
	assert_eq(LandPath.walk_tiles(m, Vector2i(0, 0), Vector2i(1, 0)), 1)


func test_tiles_outside_listed_islands_are_not_walkable() -> void:
	var m: SeaMap = MapFixtures.from_rows(["#g#"] as Array[String])  # no islands listed
	assert_eq(LandPath.walk_tiles(m, Vector2i(0, 0), Vector2i(1, 0)), -1)
	assert_true(LandPath.land_tiles(m).is_empty())


func test_steps_from_stops_at_the_limit() -> void:
	var m: SeaMap = _map(["#gggg"] as Array[String])
	var steps: Dictionary = LandPath.steps_from(m, Vector2i(0, 0), 2)
	assert_eq(steps.size(), 3)
	assert_eq(steps[Vector2i(2, 0)], 2)
	assert_false(steps.has(Vector2i(3, 0)))
