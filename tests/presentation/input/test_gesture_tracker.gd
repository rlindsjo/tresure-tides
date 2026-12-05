extends GutTest

var _t: GestureTracker


func before_each() -> void:
	_t = GestureTracker.new()


func _kinds(gs: Array[GestureTracker.Gesture]) -> Array:
	var out: Array = []
	for g: GestureTracker.Gesture in gs:
		out.append(g.kind)
	return out


func test_quick_press_and_release_is_a_tap() -> void:
	_t.press(1, Vector2(100, 100), 0)
	var gs := _t.release(1, Vector2(104, 103), 200)
	assert_eq(_kinds(gs), [GestureTracker.Kind.TAP])
	assert_eq(gs[0].position, Vector2(104, 103))


func test_release_after_a_small_wobble_is_still_a_tap() -> void:
	_t.press(1, Vector2.ZERO, 0)
	assert_eq(_t.move(1, Vector2(10, 0), 50).size(), 0)
	assert_eq(_kinds(_t.release(1, Vector2(0, 0), 100)), [GestureTracker.Kind.TAP])


func test_long_press_fires_once_and_suppresses_the_tap() -> void:
	_t.press(1, Vector2(50, 50), 0)
	assert_eq(_t.update(499).size(), 0)
	assert_eq(_kinds(_t.update(500)), [GestureTracker.Kind.LONG_PRESS])
	assert_eq(_t.update(900).size(), 0, "fires only once")
	assert_eq(_t.release(1, Vector2(50, 50), 1000).size(), 0, "no tap after a long press")


func test_long_press_can_fire_from_a_move_within_the_slop() -> void:
	_t.press(1, Vector2(50, 50), 0)
	var gs := _t.move(1, Vector2(55, 50), 600)
	assert_eq(_kinds(gs), [GestureTracker.Kind.LONG_PRESS])
	assert_eq(_t.update(700).size(), 0)


func test_slow_release_without_update_is_a_long_press_not_a_tap() -> void:
	_t.press(1, Vector2(50, 50), 0)
	assert_eq(_kinds(_t.release(1, Vector2(50, 50), 600)), [GestureTracker.Kind.LONG_PRESS])


func test_moving_past_the_slop_starts_a_drag_with_deltas() -> void:
	_t.press(1, Vector2(100, 100), 0)
	assert_eq(_t.move(1, Vector2(112, 100), 10).size(), 0, "exactly the slop is not a drag")
	var first := _t.move(1, Vector2(120, 100), 20)
	assert_eq(_kinds(first), [GestureTracker.Kind.DRAG])
	assert_eq(first[0].delta, Vector2(20, 0))
	var second := _t.move(1, Vector2(125, 110), 30)
	assert_eq(second[0].delta, Vector2(5, 10))
	assert_eq(_t.release(1, Vector2(125, 110), 40).size(), 0, "a drag does not end in a tap")


func test_a_drag_never_becomes_a_long_press() -> void:
	_t.press(1, Vector2(100, 100), 0)
	_t.move(1, Vector2(200, 100), 10)
	assert_eq(_t.update(2000).size(), 0)


func test_pinch_out_gives_a_zoom_factor_about_the_centre() -> void:
	_t.press(1, Vector2(100, 100), 0)
	_t.press(2, Vector2(200, 100), 0)
	var gs := _t.move(2, Vector2(300, 100), 10)
	assert_eq(_kinds(gs), [GestureTracker.Kind.ZOOM])
	assert_almost_eq(gs[0].factor, 2.0, 0.0001)
	assert_eq(gs[0].position, Vector2(200, 100))


func test_pinch_in_gives_a_factor_below_one() -> void:
	_t.press(1, Vector2(100, 100), 0)
	_t.press(2, Vector2(300, 100), 0)
	var gs := _t.move(2, Vector2(200, 100), 10)
	assert_almost_eq(gs[0].factor, 0.5, 0.0001)


func test_a_pinch_never_yields_a_tap_or_long_press() -> void:
	_t.press(1, Vector2(100, 100), 0)
	_t.press(2, Vector2(200, 100), 5)
	assert_true(_t.is_pinching())
	assert_eq(_t.update(900).size(), 0)
	assert_eq(_t.release(1, Vector2(100, 100), 100).size(), 0)
	assert_eq(_t.release(2, Vector2(200, 100), 110).size(), 0)
	assert_false(_t.is_pinching())


func test_the_finger_left_after_a_pinch_does_not_drag_or_tap() -> void:
	_t.press(1, Vector2(100, 100), 0)
	_t.press(2, Vector2(200, 100), 0)
	_t.release(2, Vector2(200, 100), 50)
	assert_eq(_t.move(1, Vector2(400, 400), 60).size(), 0)
	assert_eq(_t.release(1, Vector2(400, 400), 70).size(), 0)


func test_a_new_single_touch_after_a_pinch_taps_normally() -> void:
	_t.press(1, Vector2(100, 100), 0)
	_t.press(2, Vector2(200, 100), 0)
	_t.release(1, Vector2.ZERO, 10)
	_t.release(2, Vector2.ZERO, 11)
	_t.press(3, Vector2(10, 10), 100)
	assert_eq(_kinds(_t.release(3, Vector2(10, 10), 150)), [GestureTracker.Kind.TAP])


func test_mouse_left_click_is_a_tap() -> void:
	_t.mouse_button(MOUSE_BUTTON_LEFT, true, Vector2(5, 5), 0)
	var gs := _t.mouse_button(MOUSE_BUTTON_LEFT, false, Vector2(5, 5), 80)
	assert_eq(_kinds(gs), [GestureTracker.Kind.TAP])


func test_mouse_left_drag_pans() -> void:
	_t.mouse_button(MOUSE_BUTTON_LEFT, true, Vector2(5, 5), 0)
	var gs := _t.mouse_motion(Vector2(55, 5), 30)
	assert_eq(_kinds(gs), [GestureTracker.Kind.DRAG])


func test_mouse_motion_without_a_button_does_nothing() -> void:
	assert_eq(_t.mouse_motion(Vector2(55, 5), 30).size(), 0)


func test_right_click_is_an_immediate_long_press() -> void:
	var gs := _t.mouse_button(MOUSE_BUTTON_RIGHT, true, Vector2(9, 9), 0)
	assert_eq(_kinds(gs), [GestureTracker.Kind.LONG_PRESS])
	assert_eq(_t.mouse_button(MOUSE_BUTTON_RIGHT, false, Vector2(9, 9), 10).size(), 0)


func test_wheel_up_zooms_in_and_down_zooms_out_about_the_cursor() -> void:
	var up := _t.mouse_button(MOUSE_BUTTON_WHEEL_UP, true, Vector2(300, 200), 0)
	assert_gt(up[0].factor, 1.0)
	assert_eq(up[0].position, Vector2(300, 200))
	var down := _t.mouse_button(MOUSE_BUTTON_WHEEL_DOWN, true, Vector2(300, 200), 0)
	assert_lt(down[0].factor, 1.0)
	assert_almost_eq(up[0].factor * down[0].factor, 1.0, 0.0001)
