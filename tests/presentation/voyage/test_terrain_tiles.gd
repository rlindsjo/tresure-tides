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


func _quarter_tiles(m: SeaMap, c: Vector2i) -> Array[int]:
	var out: Array[int] = []
	for q: Vector3i in TerrainTiles.quarters_for(m, c):
		out.append(q.x)
	return out


func test_atlas_coords_cut_the_sheet_into_32px_quarters() -> void:
	assert_eq(TerrainTiles.atlas_coords(1, 0, 0), Vector2i(0, 0))
	assert_eq(TerrainTiles.atlas_coords(1, 1, 1), Vector2i(1, 1))
	assert_eq(TerrainTiles.atlas_coords(16, 1, 0), Vector2i(31, 0))
	assert_eq(TerrainTiles.atlas_coords(17, 0, 1), Vector2i(0, 3))
	assert_eq(TerrainTiles.atlas_coords(73, 0, 0), Vector2i(16, 8))
	assert_eq(TerrainTiles.atlas_coords(96, 1, 1), Vector2i(31, 11))


func test_quarters_come_in_nw_ne_sw_se_order_with_matching_quadrants() -> void:
	var m: SeaMap = _big_sand_block()
	var q: Array[Vector3i] = TerrainTiles.quarters_for(m, Vector2i(2, 2))
	assert_eq(q.size(), 4)
	assert_eq(Vector2i(q[0].y, q[0].z), Vector2i(0, 0))
	assert_eq(Vector2i(q[1].y, q[1].z), Vector2i(1, 0))
	assert_eq(Vector2i(q[2].y, q[2].z), Vector2i(0, 1))
	assert_eq(Vector2i(q[3].y, q[3].z), Vector2i(1, 1))


func test_sea_cell_quarters_are_all_sea() -> void:
	var m: SeaMap = _big_sand_block()
	assert_eq(_quarter_tiles(m, Vector2i(0, 0)), [73, 73, 73, 73] as Array[int])


func test_single_tile_island_has_four_outer_corner_quarters() -> void:
	var m: SeaMap = _map(["...", ".s.", "..."])
	assert_eq(_quarter_tiles(m, Vector2i(1, 1)), [1, 3, 33, 35] as Array[int])


func test_vertical_strip_quarters_use_west_and_east_edges() -> void:
	var m: SeaMap = _map(["...", ".s.", ".s.", ".s.", "..."])
	assert_eq(_quarter_tiles(m, Vector2i(1, 2)), [17, 19, 17, 19] as Array[int])


func test_horizontal_strip_quarters_use_north_and_south_edges() -> void:
	var m: SeaMap = _map([".....", ".sss.", "....."])
	assert_eq(_quarter_tiles(m, Vector2i(2, 1)), [2, 2, 34, 34] as Array[int])


func test_concave_sea_corner_quarter_is_plain_sand() -> void:
	# Cell (2,2) has land on all four sides; its SE diagonal (3,3) is sea.
	var m: SeaMap = _map([".....", ".sss.", ".sss.", ".ss..", "....."])
	var q: Array[int] = _quarter_tiles(m, Vector2i(2, 2))
	assert_has(TerrainTiles.SAND_CENTERS, q[3])


func test_sand_next_to_grass_uses_grassy_quarters() -> void:
	var m: SeaMap = _map([
		".....",
		".sss.",
		".sgs.",
		".sss.",
		".....",
	])
	# North rim cell: top quarters are the north edge, bottom quarters show grass below.
	var north: Array[int] = _quarter_tiles(m, Vector2i(2, 1))
	assert_eq([north[0], north[1]] as Array[int], [2, 2] as Array[int])
	assert_has([7, 8], north[2])
	assert_has([7, 8], north[3])
	# North-west corner cell: its SE quarter carries the grass nub of tile 6's corner.
	assert_eq(_quarter_tiles(m, Vector2i(1, 1))[3], 6)


func test_sand_quarter_with_grass_on_both_sides_uses_the_grass_corner_tiles() -> void:
	# A lone sand cell inside grass: every quarter has grass on H and V.
	var g: SeaMap = _map(["ggg", "gsg", "ggg"])
	assert_eq(_quarter_tiles(g, Vector2i(1, 1)), [36, 37, 52, 53] as Array[int])


func test_grass_cells_draw_all_quarters_from_one_grass_tile() -> void:
	var m: SeaMap = _map([
		".....",
		".sss.",
		".sgs.",
		".sss.",
		".....",
	])
	var q: Array[int] = _quarter_tiles(m, Vector2i(2, 2))
	assert_has(TerrainTiles.GRASS_TILES, q[0])
	assert_eq(q, [q[0], q[0], q[0], q[0]] as Array[int])


func test_sparkle_grass_is_rare() -> void:
	var count: int = 0
	for t: int in TerrainTiles.GRASS_TILES:
		if t == 24:
			count += 1
	assert_eq(count, 1)
	assert_eq(TerrainTiles.GRASS_TILES.size(), 15)


func test_hash_based_picks_are_pinned() -> void:
	# Pinned so a change to the variant hash is noticed (it changes every map's look).
	var m: SeaMap = _map(["ggggg", "ggggg", "ggggg", "ggggg", "ggggg"])
	var grass: Array[int] = []
	for c: Vector2i in [Vector2i(1, 1), Vector2i(2, 1), Vector2i(1, 2), Vector2i(3, 3)]:
		grass.append(_quarter_tiles(m, c)[0])
	assert_eq(grass, PINNED_GRASS)
	var r: SeaMap = _map(["rrrrr", "rrrrr", "rrrrr", "rrrrr", "rrrrr"])
	var rocks: Array[int] = []
	for c: Vector2i in [Vector2i(1, 1), Vector2i(2, 1), Vector2i(1, 2), Vector2i(3, 3)]:
		rocks.append(TerrainTiles.decoration_for(r, c))
	assert_eq(rocks, PINNED_ROCKS)


const PINNED_GRASS: Array[int] = [39, 23, 23, 40]
const PINNED_ROCKS: Array[int] = [67, 65, 65, 66]


func test_generated_maps_use_only_documented_quarter_tiles() -> void:
	for captains: int in [3, 4]:
		for seed_value: int in [1, 3, 14, 99]:
			var m: SeaMap = MapGenerator.generate(seed_value, captains)
			for y in m.height:
				for x in m.width:
					var c := Vector2i(x, y)
					var kind: int = m.get_kind(c)
					for q: Vector3i in TerrainTiles.quarters_for(m, c):
						assert_has(TerrainTiles.QUARTER_TILES, q.x)
						assert_true(q.y in [0, 1] and q.z in [0, 1])
						if kind == TileKind.Kind.SEA:
							assert_eq(q.x, 73)
						else:
							assert_ne(q.x, 73, "land never draws a sea quarter")
					var deco: int = TerrainTiles.decoration_for(m, c)
					assert_eq(deco > 0, kind == TileKind.Kind.ROCK, "rock decoration only on rock")
