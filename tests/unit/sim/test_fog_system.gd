extends GutTest

const SLOOP: int = ShipClass.Kind.SLOOP


func _sea(w: int, h: int) -> SeaMap:
	return SimHelpers.map(SimHelpers.empty_sea(w, h), [Vector2i(0, 0)] as Array[Vector2i])


func _captain(map: SeaMap) -> Captain:
	var v: Voyage = SimHelpers.voyage(SimHelpers.empty_sea(map.width, map.height),
		[Vector2i(0, 0)] as Array[Vector2i], [SLOOP] as Array[int])
	var c: Captain = v.get_state().captains[0]
	c.fog.fill(0)
	return c


func _revealed(c: Captain, map: SeaMap, x: int, y: int) -> bool:
	return c.fog[y * map.width + x] == 1


func test_in_vision_accepts_the_flat_side_and_rejects_beyond() -> void:
	assert_true(FogSystem.in_vision(Vector2(5.5, 0.0)))
	assert_true(FogSystem.in_vision(Vector2(-5.5, 2.0)))
	assert_false(FogSystem.in_vision(Vector2(5.51, 0.0)))
	assert_false(FogSystem.in_vision(Vector2(0.0, -5.51)))


func test_in_vision_cuts_the_corners() -> void:
	assert_true(FogSystem.in_vision(Vector2(4.0, 3.0)))
	assert_false(FogSystem.in_vision(Vector2(4.0, 4.0)))
	assert_false(FogSystem.in_vision(Vector2(5.5, 5.5)))
	assert_true(FogSystem.in_vision(Vector2(-4.0, -3.0)))
	# Tight pair around the corner cut at 5.5 * sqrt(2) / 2 = 3.8891 on each axis.
	assert_true(FogSystem.in_vision(Vector2(3.888, 3.888)))
	assert_false(FogSystem.in_vision(Vector2(3.892, 3.892)))
	assert_almost_eq(FogSystem.VISION_DIAGONAL, 5.5 * sqrt(2.0), 1e-9)


func test_reveal_from_a_tile_centre_gives_the_exact_octagon() -> void:
	var map: SeaMap = _sea(30, 30)
	var c: Captain = _captain(map)
	FogSystem.reveal(c, map, Vector2(15.5, 15.5))
	for dy: int in range(-8, 9):
		for dx: int in range(-8, 9):
			var expected: bool = absi(dx) <= 5 and absi(dy) <= 5 and absi(dx) + absi(dy) <= 7
			assert_eq(_revealed(c, map, 15 + dx, 15 + dy), expected, "offset %d,%d" % [dx, dy])


func test_reveal_flat_side_spans_five_tiles_each_way_along_the_axis() -> void:
	var map: SeaMap = _sea(30, 30)
	var c: Captain = _captain(map)
	FogSystem.reveal(c, map, Vector2(15.5, 15.5))
	for dy: int in range(-2, 3):
		assert_true(_revealed(c, map, 20, 15 + dy), "dx=5 dy=%d" % dy)
	assert_false(_revealed(c, map, 20, 15 + 3))
	assert_false(_revealed(c, map, 21, 15))
	assert_false(_revealed(c, map, 9, 15))


func test_reveal_cut_edge_diagonal() -> void:
	var map: SeaMap = _sea(30, 30)
	var c: Captain = _captain(map)
	FogSystem.reveal(c, map, Vector2(15.5, 15.5))
	assert_true(_revealed(c, map, 19, 18))
	assert_false(_revealed(c, map, 19, 19))
	assert_false(_revealed(c, map, 11, 11))


func test_reveal_from_an_off_centre_position_follows_tile_centres() -> void:
	var map: SeaMap = _sea(30, 30)
	var c: Captain = _captain(map)
	# Ship at x=15.9: tile 21 (centre 21.5) is 5.6 away, tile 20 is 4.6 away, tile 10 (10.5) is 5.4 away.
	FogSystem.reveal(c, map, Vector2(15.9, 15.5))
	assert_false(_revealed(c, map, 21, 15))
	assert_true(_revealed(c, map, 20, 15))
	assert_true(_revealed(c, map, 10, 15))
	assert_false(_revealed(c, map, 9, 15))


func test_reveal_clips_at_the_map_edge() -> void:
	var map: SeaMap = _sea(10, 8)
	var c: Captain = _captain(map)
	FogSystem.reveal(c, map, Vector2(0.5, 0.5))
	assert_true(_revealed(c, map, 0, 0))
	assert_true(_revealed(c, map, 5, 0))
	assert_false(_revealed(c, map, 6, 0))
	assert_true(_revealed(c, map, 4, 3))
	assert_false(_revealed(c, map, 4, 4))
	FogSystem.reveal(c, map, Vector2(9.5, 7.5))
	assert_true(_revealed(c, map, 9, 7))
	assert_true(_revealed(c, map, 4, 7))
	assert_false(_revealed(c, map, 3, 7))
