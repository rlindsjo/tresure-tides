extends GutTest

const SLOOP: int = ShipClass.Kind.SLOOP

var _runner: VoyageRunner
var _view: VoyageView
var _hud: VoyageHud


func before_each() -> void:
	var docks: Array[Vector2i] = [Vector2i(2, 2), Vector2i(20, 2)]
	var classes: Array[int] = [SLOOP, SLOOP]
	var v: Voyage = SimHelpers.voyage(SimHelpers.empty_sea(30, 10), docks, classes)
	_runner = VoyageRunner.new()
	add_child_autofree(_runner)
	_runner.setup(v)
	_view = VoyageView.new()
	add_child_autofree(_view)
	_view.setup(_runner, VoyageArt.new())
	_hud = VoyageHud.new()
	add_child_autofree(_hud)
	_hud.setup(_runner, _view)


func test_new_voyage_button_emits_the_signal() -> void:
	watch_signals(_hud)
	_hud.new_voyage_button.pressed.emit()
	assert_signal_emitted(_hud, "new_voyage_requested")


func test_recentre_is_visible_only_while_the_camera_is_not_following() -> void:
	_hud._process(0.0)
	assert_false(_hud.recentre_button.visible)
	_view.camera.pan_by_screen(Vector2(50, 0))
	_hud._process(0.0)
	assert_true(_hud.recentre_button.visible)
	_hud.recentre_button.pressed.emit()
	_hud._process(0.0)
	assert_false(_hud.recentre_button.visible)
	assert_true(_view.camera.is_following())


func test_buttons_are_at_least_48_px() -> void:
	for button: Button in [_hud.new_voyage_button, _hud.recentre_button]:
		assert_gte(button.get_combined_minimum_size().x, 48.0)
		assert_gte(button.get_combined_minimum_size().y, 48.0)


func test_minimap_tap_toggles_overview_and_is_consumed() -> void:
	var press := InputEventMouseButton.new()
	press.button_index = MOUSE_BUTTON_LEFT
	press.pressed = true
	_hud.minimap._gui_input(press)
	assert_true(_view.camera.is_overview())
	_hud.minimap._gui_input(press)
	assert_false(_view.camera.is_overview())


func test_minimap_ignores_emulated_mouse_events() -> void:
	var press := InputEventMouseButton.new()
	press.button_index = MOUSE_BUTTON_LEFT
	press.pressed = true
	press.device = InputEvent.DEVICE_ID_EMULATION
	_hud.minimap._gui_input(press)
	assert_false(_view.camera.is_overview())


func test_minimap_keeps_the_map_aspect() -> void:
	var size: Vector2 = _hud.minimap.custom_minimum_size
	assert_eq(size.x, 220.0)
	assert_almost_eq(size.x / size.y, 3.0, 0.05)


func test_toast_layer_shows_a_label_that_frees_itself() -> void:
	var label: Label = _hud.toasts.show_toast("Hi", Vector2(3, 3))
	assert_not_null(label)
	assert_eq(_hud.toasts.get_child_count(), 1)
	await wait_seconds(ToastLayer.LIFETIME + 0.4)
	assert_eq(_hud.toasts.get_child_count(), 0)
