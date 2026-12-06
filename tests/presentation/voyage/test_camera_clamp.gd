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

