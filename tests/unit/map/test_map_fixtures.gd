extends GutTest


func test_builds_each_tile_kind() -> void:
	var m: SeaMap = MapFixtures.from_rows([".#gr"])
	assert_not_null(m)
	assert_eq(m.get_kind(Vector2i(0, 0)), TileKind.Kind.SEA)
	assert_eq(m.get_kind(Vector2i(1, 0)), TileKind.Kind.SAND)
	assert_eq(m.get_kind(Vector2i(2, 0)), TileKind.Kind.GRASS)
	assert_eq(m.get_kind(Vector2i(3, 0)), TileKind.Kind.ROCK)


func test_unknown_character_gives_null() -> void:
	assert_null(MapFixtures.from_rows(["..x"]))


func test_uneven_rows_give_null() -> void:
	assert_null(MapFixtures.from_rows(["...", ".."]))


func test_no_rows_gives_null() -> void:
	assert_null(MapFixtures.from_rows([]))
