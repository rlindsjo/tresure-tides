extends GutTest
## The harbour screen's panels: touch targets, scrolling, refresh and the
## "While you were away" box.

const T0: int = 100000

var _screen: HarbourScreen
var _state: HarbourState
var _now: int = T0


func before_each() -> void:
	_now = T0
	_state = HarbourState.new_game()
	_state.last_seen = T0
	# The game's window size: the headless test window is square.
	var window := SubViewport.new()
	window.size = Vector2i(1280, 720)
	add_child_autofree(window)
	_screen = HarbourScreen.new()
	window.add_child(_screen)
	_screen.clock = func() -> int: return _now
	_screen.setup(_state)


func _visible_buttons() -> Array[Button]:
	var out: Array[Button] = []
	for node: Node in _screen.find_children("*", "Button", true, false):
		if (node as Button).is_visible_in_tree():
			out.append(node)
	return out


func _away() -> HarbourAway:
	var away := HarbourAway.new()
	away.wood = 3
	return away


func test_every_button_is_a_touch_target_and_long_texts_stay_in_the_panel() -> void:
	for plot: int in [0, 1]:
		_screen.select_plot(plot)
		await wait_frames(3)
		for button: Button in _visible_buttons():
			assert_gte(button.size.y, HarbourButton.MIN_HEIGHT, button.text)
		assert_eq(_screen.build_panel.size.x, HarbourBuildPanel.WIDTH)
	_screen.show_away(_away())
	await wait_frames(2)
	assert_gte(_screen.away_panel.ok_button.size.y, HarbourButton.MIN_HEIGHT)


func test_unaffordable_buttons_are_greyed() -> void:
	_screen.select_plot(1)
	var greyed: int = 0
	for button: Button in _visible_buttons():
		if button.disabled:
			greyed += 1
			var style: StyleBoxFlat = button.get_theme_stylebox("disabled")
			assert_eq(style.bg_color, HarbourButton.DISABLED_FILL)
			assert_eq(button.get_theme_color("font_disabled_color"), HarbourButton.DISABLED_TEXT)
	assert_gt(greyed, 0)


func test_the_free_plot_panel_fits_the_window_and_a_short_one_is_not_stretched() -> void:
	var bottom: float = _screen.get_viewport_rect().size.y - PanelStyle.SCREEN_MARGIN
	_screen.select_plot(1)
	await wait_frames(3)
	assert_lte(_screen.build_panel.position.y + _screen.build_panel.size.y, bottom + 0.5)
	assert_true(_screen.build_panel.close_button.is_visible_in_tree())
	_screen.select_plot(7)
	await wait_frames(3)
	# Four statue rows, shorter than the window (it was 200 before statues).
	assert_lt(_screen.build_panel.size.y, 400.0)


func test_the_scroll_position_survives_the_refresh() -> void:
	_screen.select_plot(1)
	await wait_frames(3)
	var scroll: ScrollContainer = _screen.build_panel.scroll
	scroll.scroll_vertical = 30
	assert_eq(scroll.scroll_vertical, 30, "there is something to scroll")
	for i: int in 3:
		_screen._process(HarbourScreen.REFRESH_SECONDS)
		await wait_frames(3)
	assert_eq(scroll.scroll_vertical, 30)
	_screen.select_plot(2)
	await wait_frames(2)
	assert_eq(scroll.scroll_vertical, 0, "another plot starts at the top")


func test_scrolled_buttons_let_a_drag_through() -> void:
	_screen.select_plot(1)
	for node: Node in _screen.build_panel.scroll.find_children("*", "Button", true, false):
		assert_eq((node as Button).mouse_filter, Control.MOUSE_FILTER_PASS)


func test_a_build_finishes_while_the_panel_is_closed() -> void:
	var dock: HarbourBuilding = _state.buildings[BuildingData.DOCK]
	dock.upgrade_to = 2
	dock.ready_at = T0 + 30
	_now = T0 + 31
	_screen._process(HarbourScreen.REFRESH_SECONDS)
	assert_eq(dock.level, 2)


func test_the_away_box_stays_until_ok_and_blocks_taps() -> void:
	_screen.show_away(null)
	assert_false(_screen.away_panel.visible)
	_screen.show_away(_away())
	_screen._process(HarbourScreen.REFRESH_SECONDS)
	assert_true(_screen.away_panel.visible)
	var tap := InputEventScreenTouch.new()
	tap.pressed = true
	tap.position = _screen.get_canvas_transform() \
			* (_screen.view.transform * HarbourLayout.plot_center(0))
	_screen._unhandled_input(tap)
	assert_eq(_screen.selected_plot, -1)
	_screen.away_panel.ok_button.pressed.emit()
	assert_false(_screen.away_panel.visible)
	_screen._unhandled_input(tap)
	assert_eq(_screen.selected_plot, 0)
