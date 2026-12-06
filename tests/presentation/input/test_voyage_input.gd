extends GutTest

const SLOOP: int = ShipClass.Kind.SLOOP
const VIEW_TILE: float = 64.0


class ScriptedSource extends CommandSource:
	func accepts_player_commands() -> bool:
		return false


var _runner: VoyageRunner
var _cam: VoyageCamera
var _input: VoyageInput


func _build(source: CommandSource = null) -> void:
	var rows: Array[String] = SimHelpers.empty_sea(40, 30)
	var v: Voyage = SimHelpers.voyage(rows, [Vector2i(20, 15)] as Array[Vector2i],
		[SLOOP] as Array[int])
	SimHelpers.put(v, v.get_state().captain_for_slot(0).id, Vector2i(20, 15))
	_runner = VoyageRunner.new()
	add_child_autofree(_runner)
	_runner.setup(v, source)
	_cam = VoyageCamera.new()
	add_child_autofree(_cam)
	_cam.setup(_runner)
	_input = VoyageInput.new()
	add_child_autofree(_input)
	_input.setup(_runner, _cam)


func _ship() -> Ship:
	return _runner.voyage.get_state().first_ship_of(_runner.player_captain_id)


## Screen position of the middle of the cell `dx` tiles right of the camera's centre cell.
func _screen_of(dx: int) -> Vector2:
	var centre_cell := Vector2i(int(floor(_cam.position.x / VIEW_TILE)),
			int(floor(_cam.position.y / VIEW_TILE)))
	var world := (Vector2(centre_cell) + Vector2(dx + 0.5, 0.5)) * VIEW_TILE
	return _cam.get_viewport_rect().size * 0.5 + (world - _cam.position) * _cam.zoom.x


func _centre_cell() -> Vector2i:
	return Vector2i(int(floor(_cam.position.x / VIEW_TILE)), int(floor(_cam.position.y / VIEW_TILE)))


func _touch(pressed: bool, pos: Vector2, index: int = 0) -> InputEventScreenTouch:
	var e := InputEventScreenTouch.new()
	e.index = index
	e.pressed = pressed
	e.position = pos
	return e


func _click(button: int, pressed: bool, pos: Vector2) -> InputEventMouseButton:
	var e := InputEventMouseButton.new()
	e.button_index = button
	e.pressed = pressed
	e.position = pos
	return e


func _tap_sails_to_the_tapped_cell(zoom: float) -> void:
	_build()
	_cam.zoom = Vector2.ONE * zoom
	_cam.pan_by_screen(Vector2.ZERO)  # re-clamp
	var pos: Vector2 = _screen_of(3)
	_input.handle_event(_touch(true, pos), 0)
	_input.handle_event(_touch(false, pos), 100)
	_runner.step_once()
	assert_eq(_ship().path.back(), _centre_cell() + Vector2i(3, 0))


func test_tap_sails_to_the_cell_at_zoom_half() -> void:
	_tap_sails_to_the_tapped_cell(0.5)


func test_tap_sails_to_the_cell_at_zoom_one() -> void:
	_tap_sails_to_the_tapped_cell(1.0)


func test_tap_sails_to_the_cell_at_zoom_two() -> void:
	_tap_sails_to_the_tapped_cell(2.0)


func test_an_order_makes_the_camera_follow_again() -> void:
	_build()
	_cam.pan_by_screen(Vector2(10, 0))
	var pos: Vector2 = _screen_of(3)
	_input.handle_event(_touch(true, pos), 0)
	_input.handle_event(_touch(false, pos), 100)
	assert_true(_cam.is_following())


func test_mouse_click_also_orders() -> void:
	_build()
	var pos: Vector2 = _screen_of(2)
	_input.handle_event(_click(MOUSE_BUTTON_LEFT, true, pos), 0)
	_input.handle_event(_click(MOUSE_BUTTON_LEFT, false, pos), 50)
	_runner.step_once()
	assert_false(_ship().path.is_empty())


func test_a_tap_that_picks_nothing_does_nothing() -> void:
	_build()
	# Far outside the map: OrderPicker returns null.
	var pos := Vector2(-5000, -5000)
	_input.handle_event(_touch(true, pos), 0)
	_input.handle_event(_touch(false, pos), 50)
	_runner.step_once()
	assert_true(_ship().path.is_empty())


func _start_sailing() -> void:
	_runner.submit_player(SimHelpers.sail(_runner.voyage, _runner.player_captain_id, 0, Vector2i(30, 15)))
	_runner.step_once()
	assert_false(_ship().path.is_empty())


func test_right_click_cancels_the_order() -> void:
	_build()
	_start_sailing()
	_input.handle_event(_click(MOUSE_BUTTON_RIGHT, true, Vector2(100, 100)), 0)
	_runner.step_once()
	assert_true(_ship().path.is_empty())


func test_long_press_cancels_the_order() -> void:
	_build()
	_start_sailing()
	_input.handle_event(_touch(true, Vector2(100, 100)), 0)
	_input.process_at(600)
	_runner.step_once()
	assert_true(_ship().path.is_empty())
	_input.handle_event(_touch(false, Vector2(100, 100)), 700)
	_runner.step_once()
	assert_true(_ship().path.is_empty(), "the release after a long press is not a tap")


func test_a_tap_with_a_replay_source_does_nothing() -> void:
	_build(ScriptedSource.new())
	var pos: Vector2 = _screen_of(3)
	_input.handle_event(_touch(true, pos), 0)
	_input.handle_event(_touch(false, pos), 100)
	_runner.step_once()
	assert_true(_ship().path.is_empty())


func test_emulated_mouse_events_are_ignored() -> void:
	_build()
	var pos: Vector2 = _screen_of(3)
	var down := _click(MOUSE_BUTTON_LEFT, true, pos)
	down.device = InputEvent.DEVICE_ID_EMULATION
	var up := _click(MOUSE_BUTTON_LEFT, false, pos)
	up.device = InputEvent.DEVICE_ID_EMULATION
	_input.handle_event(down, 0)
	_input.handle_event(up, 50)
	_runner.step_once()
	assert_true(_ship().path.is_empty())


func test_a_cancelled_touch_makes_no_order() -> void:
	_build()
	var pos: Vector2 = _screen_of(3)
	_input.handle_event(_touch(true, pos), 0)
	var c := _touch(false, pos)
	c.canceled = true
	_input.handle_event(c, 50)
	_input.handle_event(_touch(false, pos), 60)
	_runner.step_once()
	assert_true(_ship().path.is_empty())


func test_dragging_pans_and_stops_following() -> void:
	_build()
	_input.handle_event(_touch(true, Vector2(500, 300)), 0)
	var d := InputEventScreenDrag.new()
	d.position = Vector2(400, 300)
	d.index = 0
	_input.handle_event(d, 10)
	assert_false(_cam.is_following())


func test_wheel_zooms_the_camera() -> void:
	_build()
	_input.handle_event(_click(MOUSE_BUTTON_WHEEL_UP, true, Vector2(640, 360)), 0)
	assert_gt(_cam.zoom.x, 1.0)


func test_trackpad_magnify_zooms_and_pan_moves() -> void:
	_build()
	var m := InputEventMagnifyGesture.new()
	m.factor = 1.3
	m.position = Vector2(640, 360)
	_input.handle_event(m, 0)
	assert_gt(_cam.zoom.x, 1.0)
	_cam.recentre()
	var p := InputEventPanGesture.new()
	p.delta = Vector2(1, 0)
	_input.handle_event(p, 10)
	assert_false(_cam.is_following())


## Adds a second player ship 4 tiles right of the first and returns it.
func _add_second_ship() -> Ship:
	return SimHelpers.add_ship(_runner.voyage, _runner.player_captain_id, Vector2i(24, 15))


func _tap(pos: Vector2) -> void:
	_input.handle_event(_touch(true, pos), 0)
	_input.handle_event(_touch(false, pos), 100)


func test_a_tap_on_an_own_ship_selects_it_and_sends_no_order() -> void:
	_build()
	var second: Ship = _add_second_ship()
	_tap(_cam.world_to_screen(second.position))
	assert_eq(_runner.selection.selected_id, second.id)
	_runner.step_once()
	assert_true(_ship().path.is_empty())
	assert_true(second.path.is_empty())


func test_a_tap_within_the_select_radius_selects() -> void:
	_build()
	var second: Ship = _add_second_ship()
	_tap(_cam.world_to_screen(second.position) + Vector2(ShipHitTest.SELECT_RADIUS_PX - 2.0, 0))
	assert_eq(_runner.selection.selected_id, second.id)


func test_a_tap_elsewhere_orders_the_selected_ship_by_its_id() -> void:
	_build()
	var second: Ship = _add_second_ship()
	_runner.selection.select(_runner.voyage.get_state(), second.id)
	_tap(_screen_of(-6))
	_runner.step_once()
	assert_false(second.path.is_empty(), "the selected ship got the order")
	assert_true(_ship().path.is_empty(), "the other ship did not")


func test_a_long_press_cancels_only_the_selected_ships_order() -> void:
	_build()
	var second: Ship = _add_second_ship()
	_runner.submit_player(SimHelpers.sail(_runner.voyage, _runner.player_captain_id, 0, Vector2i(30, 15)))
	var other: SailToCommand = SimHelpers.sail(_runner.voyage, _runner.player_captain_id, 0, Vector2i(30, 12))
	other.ship_id = second.id
	_runner.submit_player(other)
	_runner.step_once()
	_runner.selection.select(_runner.voyage.get_state(), second.id)
	_input.handle_event(_touch(true, Vector2(100, 100)), 0)
	_input.process_at(600)
	_runner.step_once()
	assert_true(second.path.is_empty(), "selected ship cancelled")
	assert_false(_ship().path.is_empty(), "the other ship keeps sailing")
