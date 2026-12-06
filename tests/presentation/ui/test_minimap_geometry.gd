extends GutTest

const MAP := Vector2i(64, 40)


func test_map_rect_keeps_the_aspect_and_centres() -> void:
	var rect: Rect2 = MinimapGeometry.map_rect(MAP, Vector2(220.0, 200.0))
	assert_almost_eq(rect.size.x / rect.size.y, 64.0 / 40.0, 0.001)
	assert_almost_eq(rect.size.x, 220.0, 0.001)
	assert_almost_eq(rect.position.y, (200.0 - rect.size.y) * 0.5, 0.001)
	assert_eq(rect.position.x, 0.0)


func test_map_rect_fits_a_tall_box_by_height() -> void:
	var rect: Rect2 = MinimapGeometry.map_rect(MAP, Vector2(400.0, 100.0))
	assert_almost_eq(rect.size.y, 100.0, 0.001)
	assert_almost_eq(rect.position.x, (400.0 - rect.size.x) * 0.5, 0.001)


func test_map_rect_of_an_empty_map_or_box_is_empty() -> void:
	assert_eq(MinimapGeometry.map_rect(Vector2i.ZERO, Vector2(10, 10)), Rect2())
	assert_eq(MinimapGeometry.map_rect(MAP, Vector2.ZERO), Rect2())


func test_tile_to_point_maps_corners_onto_the_rect() -> void:
	var rect := Rect2(Vector2(10, 20), Vector2(128, 80))
	assert_eq(MinimapGeometry.tile_to_point(Vector2.ZERO, MAP, rect), rect.position)
	assert_eq(MinimapGeometry.tile_to_point(Vector2(MAP), MAP, rect), rect.end)
	assert_eq(MinimapGeometry.tile_to_point(Vector2(32, 20), MAP, rect), Vector2(74, 60))


func test_view_rect_is_scaled_onto_the_minimap() -> void:
	var rect := Rect2(Vector2.ZERO, Vector2(128, 80))
	var view: Rect2 = MinimapGeometry.view_rect(Rect2(Vector2(10, 10), Vector2(20, 11)), MAP, rect)
	assert_eq(view, Rect2(Vector2(20, 20), Vector2(40, 22)))


func test_view_rect_is_cut_to_the_map_when_the_camera_overhangs() -> void:
	var rect := Rect2(Vector2(10, 10), Vector2(128, 80))
	var view: Rect2 = MinimapGeometry.view_rect(Rect2(Vector2(-4, -2), Vector2(20, 11)), MAP, rect)
	assert_eq(view.position, rect.position)
	assert_eq(view.end, Vector2(10, 10) + Vector2(16, 9) * 2.0)


func test_point_to_tile_maps_rect_corners_and_centre() -> void:
	var rect := Rect2(Vector2(10, 20), Vector2(128, 80))
	assert_eq(MinimapGeometry.point_to_tile(rect.position, MAP, rect), Vector2.ZERO)
	assert_eq(MinimapGeometry.point_to_tile(rect.end, MAP, rect), Vector2(MAP))
	assert_eq(MinimapGeometry.point_to_tile(rect.get_center(), MAP, rect), Vector2(32, 20))


func test_point_to_tile_clamps_points_outside_the_map_rect() -> void:
	var rect := Rect2(Vector2(10, 20), Vector2(128, 80))
	assert_eq(MinimapGeometry.point_to_tile(Vector2(-50, -50), MAP, rect), Vector2.ZERO)
	# Right of the rect clamps x to 64; y = (30 - 20) / 80 * 40 = 5 tiles.
	assert_eq(MinimapGeometry.point_to_tile(Vector2(900, 30), MAP, rect), Vector2(64, 5))


func test_point_to_tile_inverts_tile_to_point() -> void:
	var rect := Rect2(Vector2(10, 20), Vector2(128, 80))
	var tile := Vector2(17.5, 31.0)
	var back: Vector2 = MinimapGeometry.point_to_tile(MinimapGeometry.tile_to_point(tile, MAP, rect), MAP, rect)
	assert_almost_eq(back.x, tile.x, 0.001)
	assert_almost_eq(back.y, tile.y, 0.001)


func test_point_to_tile_with_an_empty_rect_is_the_map_middle() -> void:
	assert_eq(MinimapGeometry.point_to_tile(Vector2(5, 5), MAP, Rect2()), Vector2(32, 20))
