extends GutTest

const VIEW := Vector2(1280, 720)
const T: float = 64.0


func test_a_centre_inside_the_bounds_is_unchanged() -> void:
	var c := Vector2(1500, 1000)
	assert_eq(CameraClamp.clamp_center(c, Vector2i(48, 30), VIEW, 1.0), c)


func test_the_view_is_clamped_to_the_map_plus_a_two_tile_margin() -> void:
	var map := Vector2i(48, 30)
	var low := CameraClamp.clamp_center(Vector2(-5000, -5000), map, VIEW, 1.0)
	assert_eq(low, Vector2(-2.0 * T, -2.0 * T) + VIEW * 0.5)
	var high := CameraClamp.clamp_center(Vector2(99999, 99999), map, VIEW, 1.0)
	assert_eq(high, Vector2(50.0 * T, 32.0 * T) - VIEW * 0.5)


func test_zooming_in_shrinks_the_view_so_the_clamp_reaches_further() -> void:
	var c := CameraClamp.clamp_center(Vector2(-5000, 1000), Vector2i(48, 30), VIEW, 2.0)
	assert_eq(c.x, -2.0 * T + VIEW.x / 4.0)


func test_a_map_smaller_than_the_view_is_centred() -> void:
	var map := Vector2i(8, 6)
	var c := CameraClamp.clamp_center(Vector2(0, 0), map, VIEW, 0.5)
	assert_eq(c, Vector2(map) * T * 0.5)


func test_only_the_axis_that_is_too_small_is_centred() -> void:
	var map := Vector2i(10, 60)
	var c := CameraClamp.clamp_center(Vector2(0, 0), map, VIEW, 1.0)
	assert_eq(c.x, 5.0 * T)
	assert_eq(c.y, -2.0 * T + VIEW.y * 0.5)


func test_overview_zoom_fits_the_whole_map_48_by_30() -> void:
	_check_overview(Vector2i(48, 30))


func test_overview_zoom_fits_the_whole_map_64_by_40() -> void:
	_check_overview(Vector2i(64, 40))


func _check_overview(map: Vector2i) -> void:
	var z: float = CameraClamp.fit_zoom(map, VIEW)
	var shown: Vector2 = VIEW / z
	var world := Vector2(map) * T
	assert_true(shown.x >= world.x - 0.01 and shown.y >= world.y - 0.01)
	# One axis fits exactly.
	assert_true(is_equal_approx(shown.x, world.x) or is_equal_approx(shown.y, world.y))
	var c: Vector2 = CameraClamp.clamp_center(world * 0.5, map, VIEW, z)
	var view_rect := Rect2(c - shown * 0.5, shown)
	assert_true(view_rect.encloses(Rect2(Vector2.ZERO, world)), "whole map visible")


func test_zoom_is_limited_to_half_to_double() -> void:
	assert_eq(CameraClamp.clamp_zoom(0.1), 0.5)
	assert_eq(CameraClamp.clamp_zoom(9.0), 2.0)
	assert_eq(CameraClamp.clamp_zoom(1.3), 1.3)


func test_screen_centre_maps_to_the_camera_centre() -> void:
	var c := Vector2(700, 300)
	assert_eq(CameraClamp.screen_to_world(VIEW * 0.5, c, VIEW, 1.7), c)


func test_zooming_keeps_the_point_under_the_cursor_fixed() -> void:
	var c := Vector2(700, 300)
	var screen := Vector2(1000, 150)
	var before := CameraClamp.screen_to_world(screen, c, VIEW, 1.0)
	var c2 := CameraClamp.center_after_zoom(screen, c, VIEW, 1.0, 1.6)
	var after := CameraClamp.screen_to_world(screen, c2, VIEW, 1.6)
	assert_almost_eq(before.x, after.x, 0.001)
	assert_almost_eq(before.y, after.y, 0.001)


const VIEW_1280: Vector2 = Vector2(1280, 720)


func test_overview_zoom_fits_the_map_into_the_free_band() -> void:
	var zoom: float = CameraClamp.overview_zoom(Vector2i(64, 40), VIEW_1280, Vector2(170, 150))
	var map_px: Vector2 = Vector2(64, 40) * 64.0 * zoom
	assert_lte(map_px.x, 1280.0 + 0.01)
	assert_lte(map_px.y, 720.0 - 320.0 + 0.01)
	assert_true(is_equal_approx(map_px.x, 1280.0) or is_equal_approx(map_px.y, 400.0))


func test_overview_center_leaves_the_insets_clear_top_and_bottom() -> void:
	var inset := Vector2(170, 150)
	var zoom: float = CameraClamp.overview_zoom(Vector2i(64, 40), VIEW_1280, inset)
	var center: Vector2 = CameraClamp.overview_center(Vector2i(64, 40), zoom, inset)
	var top_screen: float = 360.0 + (0.0 - center.y) * zoom
	var bottom_screen: float = 360.0 + (40.0 * 64.0 - center.y) * zoom
	assert_gte(top_screen, 170.0 - 0.01)
	assert_lte(bottom_screen, 720.0 - 150.0 + 0.01)


func test_overview_with_no_inset_is_the_plain_fit_and_map_middle() -> void:
	assert_eq(CameraClamp.overview_zoom(Vector2i(64, 40), VIEW_1280, Vector2.ZERO),
		CameraClamp.fit_zoom(Vector2i(64, 40), VIEW_1280))
	assert_eq(CameraClamp.overview_center(Vector2i(64, 40), 0.3, Vector2.ZERO), Vector2(2048, 1280))
