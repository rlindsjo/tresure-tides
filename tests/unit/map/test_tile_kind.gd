extends GutTest


func test_only_sea_is_sailable() -> void:
	assert_true(TileKind.is_sailable(TileKind.Kind.SEA))
	assert_false(TileKind.is_sailable(TileKind.Kind.SAND))
	assert_false(TileKind.is_sailable(TileKind.Kind.GRASS))
	assert_false(TileKind.is_sailable(TileKind.Kind.ROCK))


func test_kind_values_are_stable_ints() -> void:
	assert_eq(TileKind.Kind.SEA, 0)
	assert_eq(TileKind.Kind.SAND, 1)
	assert_eq(TileKind.Kind.GRASS, 2)
	assert_eq(TileKind.Kind.ROCK, 3)
