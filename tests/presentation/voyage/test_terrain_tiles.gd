extends GutTest
## TerrainTiles picks a Kenney tile from a cell's kind and 8 neighbours.

const SEA: int = 73


## Rows of chars: '.' sea, 's' sand, 'g' grass, 'r' rock.
func _map(rows: Array[String]) -> SeaMap:
	var m: SeaMap = SeaMap.create(rows[0].length(), rows.size())
	for y in rows.size():
		for x in rows[y].length():
			var kind: int = TileKind.Kind.SEA
			match rows[y][x]:
				"s":
					kind = TileKind.Kind.SAND
				"g":
					kind = TileKind.Kind.GRASS
				"r":
					kind = TileKind.Kind.ROCK
			m.set_kind(Vector2i(x, y), kind)
	return m


func _big_sand_block() -> SeaMap:
	return _map([
		".....",
		".sss.",
		".sss.",
		".sss.",
		".....",
	])


func test_open_sea_uses_the_sea_tile() -> void:
	var m: SeaMap = _big_sand_block()
	assert_eq(TerrainTiles.tile_for(m, Vector2i(0, 0)), SEA)
	assert_eq(TerrainTiles.tile_for(m, Vector2i(4, 2)), SEA)


func test_straight_coasts_use_the_edge_tile_for_each_side() -> void:
	var m: SeaMap = _big_sand_block()
	assert_eq(TerrainTiles.tile_for(m, Vector2i(2, 1)), 2, "north coast")
	assert_eq(TerrainTiles.tile_for(m, Vector2i(2, 3)), 34, "south coast")
	assert_eq(TerrainTiles.tile_for(m, Vector2i(1, 2)), 17, "west coast")
	assert_eq(TerrainTiles.tile_for(m, Vector2i(3, 2)), 19, "east coast")


func test_outer_corners_use_the_corner_tiles() -> void:
	var m: SeaMap = _big_sand_block()
	assert_eq(TerrainTiles.tile_for(m, Vector2i(1, 1)), 1, "north-west")
	assert_eq(TerrainTiles.tile_for(m, Vector2i(3, 1)), 3, "north-east")
	assert_eq(TerrainTiles.tile_for(m, Vector2i(1, 3)), 33, "south-west")
	assert_eq(TerrainTiles.tile_for(m, Vector2i(3, 3)), 35, "south-east")


func test_sand_interior_uses_a_sand_centre_tile() -> void:
	var m: SeaMap = _map([
		".....",
		".sss.",
		".sss.",
		".sss.",
		".....",
	])
	assert_has(TerrainTiles.SAND_CENTERS, TerrainTiles.tile_for(m, Vector2i(2, 2)))


func test_inner_corner_falls_back_to_a_sand_centre_not_a_hole() -> void:
	# L shape: cell (2,2) has land on all four sides but sea on its diagonal (3,3).
	var m: SeaMap = _map([
		".....",
		".sss.",
		".sss.",
		".ss..",
		".....",
	])
	assert_has(TerrainTiles.SAND_CENTERS, TerrainTiles.tile_for(m, Vector2i(2, 2)))
	# Its neighbour below is a south-east outer corner.
	assert_eq(TerrainTiles.tile_for(m, Vector2i(2, 3)), 35)


func test_thin_horizontal_strip_uses_end_tiles_and_centres() -> void:
	var m: SeaMap = _map([
		".....",
		".sss.",
		".....",
	])
	assert_eq(TerrainTiles.tile_for(m, Vector2i(1, 1)), 17, "west end")
	assert_eq(TerrainTiles.tile_for(m, Vector2i(3, 1)), 19, "east end")
	assert_has(TerrainTiles.SAND_CENTERS, TerrainTiles.tile_for(m, Vector2i(2, 1)))


func test_thin_vertical_strip_uses_end_tiles_and_centres() -> void:
	var m: SeaMap = _map([
		"...",
		".s.",
		".s.",
		".s.",
		"...",
	])
	assert_eq(TerrainTiles.tile_for(m, Vector2i(1, 1)), 2, "north end")
	assert_eq(TerrainTiles.tile_for(m, Vector2i(1, 3)), 34, "south end")
	assert_has(TerrainTiles.SAND_CENTERS, TerrainTiles.tile_for(m, Vector2i(1, 2)))


func test_single_sand_tile_is_a_plain_sand_tile_not_sea() -> void:
	var m: SeaMap = _map([
		"...",
		".s.",
		"...",
	])
	var tile: int = TerrainTiles.tile_for(m, Vector2i(1, 1))
	assert_has(TerrainTiles.SAND_CENTERS, tile)
	assert_ne(tile, SEA)


func test_grass_interior_uses_a_grass_tile() -> void:
	var m: SeaMap = _map([
		".....",
		".sss.",
		".sgs.",
		".sss.",
		".....",
	])
	assert_has(TerrainTiles.GRASS_TILES, TerrainTiles.tile_for(m, Vector2i(2, 2)))


func test_sand_rim_over_grass_uses_the_grassy_edge_and_corner_tiles() -> void:
	var m: SeaMap = _map([
		".....",
		".sss.",
		".sgs.",
		".sss.",
		".....",
	])
	assert_has([7, 8], TerrainTiles.tile_for(m, Vector2i(2, 1)))
	assert_has([55, 56], TerrainTiles.tile_for(m, Vector2i(2, 3)))
	assert_has([22, 38], TerrainTiles.tile_for(m, Vector2i(1, 2)))
	assert_has([25, 41], TerrainTiles.tile_for(m, Vector2i(3, 2)))
	assert_eq(TerrainTiles.tile_for(m, Vector2i(1, 1)), 6)
	assert_eq(TerrainTiles.tile_for(m, Vector2i(3, 1)), 9)
	assert_eq(TerrainTiles.tile_for(m, Vector2i(1, 3)), 54)
	assert_eq(TerrainTiles.tile_for(m, Vector2i(3, 3)), 57)


func test_sand_rim_without_grass_behind_uses_plain_tiles() -> void:
	# A 2-thick sand island has no grass, so no grassy variants.
	var m: SeaMap = _big_sand_block()
	assert_eq(TerrainTiles.tile_for(m, Vector2i(2, 1)), 2)


func test_rock_cell_draws_grass_with_a_rock_decoration() -> void:
	var m: SeaMap = _map([
		".....",
		".sss.",
		".srs.",
		".sss.",
		".....",
	])
	var c := Vector2i(2, 2)
	assert_has(TerrainTiles.GRASS_TILES, TerrainTiles.tile_for(m, c))
	assert_has(TerrainTiles.ROCK_TILES, TerrainTiles.decoration_for(m, c))
	assert_eq(TerrainTiles.decoration_for(m, Vector2i(1, 1)), 0)


func test_map_edge_reads_as_sea_not_rock() -> void:
	# Sand touching the map border still gets coast tiles, and the border cells
	# are not treated as land.
	var m: SeaMap = _map([
		"ss",
		"ss",
	])
	assert_eq(TerrainTiles.tile_for(m, Vector2i(0, 0)), 1)
	assert_eq(TerrainTiles.tile_for(m, Vector2i(1, 1)), 35)
	assert_eq(TerrainTiles.tile_for(m, Vector2i(-1, 0)), SEA, "out of bounds draws as sea")


func test_same_cell_always_gets_the_same_tile() -> void:
	var m: SeaMap = _big_sand_block()
	for y in 5:
		for x in 5:
			var c := Vector2i(x, y)
			assert_eq(TerrainTiles.tile_for(m, c), TerrainTiles.tile_for(m, c))


func test_every_cell_of_a_generated_map_gets_a_valid_tile() -> void:
	var m: SeaMap = MapGenerator.generate(14, 4)
	for y in m.height:
		for x in m.width:
			var t: int = TerrainTiles.tile_for(m, Vector2i(x, y))
			assert_between(t, 1, 96, "tile at %d,%d" % [x, y])
