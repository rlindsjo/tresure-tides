extends GutTest
## GrassPlants: bushes only on grass with enough grass around it.


func _map(size: int, kind: int) -> SeaMap:
	var m: SeaMap = SeaMap.create(size, size)
	for y in size:
		for x in size:
			m.set_kind(Vector2i(x, y), kind)
	return m


func test_a_large_grass_area_gets_plants() -> void:
	assert_gt(GrassPlants.plan(_map(12, TileKind.Kind.GRASS)).size(), 0)


func test_sand_and_rock_get_no_plants() -> void:
	assert_eq(GrassPlants.plan(_map(12, TileKind.Kind.SAND)).size(), 0)
	assert_eq(GrassPlants.plan(_map(12, TileKind.Kind.ROCK)).size(), 0)


func test_a_single_grass_cell_gets_no_plants() -> void:
	var m: SeaMap = _map(6, TileKind.Kind.SAND)
	m.set_kind(Vector2i(2, 2), TileKind.Kind.GRASS)
	assert_eq(GrassPlants.plan(m).size(), 0)


func test_same_map_gives_the_same_plants() -> void:
	assert_eq(GrassPlants.plan(_map(12, TileKind.Kind.GRASS)), GrassPlants.plan(_map(12, TileKind.Kind.GRASS)))
