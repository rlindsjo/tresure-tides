extends GutTest
## The playtest flow: start panel -> voyage -> new voyage -> voyage, no leaks.

var _main: Main


func before_each() -> void:
	_main = Main.new()
	add_child_autofree(_main)


func _children_after_frame() -> int:
	await get_tree().process_frame
	return _main.get_child_count()


func test_starts_on_the_start_panel() -> void:
	assert_not_null(_main.start_panel)
	assert_null(_main.voyage_scene)


func test_start_builds_a_voyage_and_removes_the_panel() -> void:
	_main.start_voyage(3, 5, 14)
	await get_tree().process_frame
	assert_not_null(_main.voyage_scene)
	assert_null(_main.start_panel)
	assert_eq(_main.voyage_scene.runner.voyage.get_state().captains.size(), 3)
	assert_eq(_main.voyage_scene.runner.voyage.get_state().duration_ticks, 5 * 60 * 20)
	assert_eq(_main.get_child_count(), 1)


func test_new_voyage_cycle_leaves_no_extra_nodes() -> void:
	var before: int = Performance.get_monitor(Performance.OBJECT_NODE_COUNT) as int
	for i: int in 3:
		_main.start_voyage(4, 5, 14 + i)
		await get_tree().process_frame
		_main.voyage_scene.hud.new_voyage_button.pressed.emit()
		await get_tree().process_frame
		await get_tree().process_frame
		assert_not_null(_main.start_panel)
		assert_eq(_main.get_child_count(), 1)
	var after: int = Performance.get_monitor(Performance.OBJECT_NODE_COUNT) as int
	assert_eq(after, before, "node count is the same after restarts")
	assert_eq(Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT), 0.0)


func test_end_overlay_appears_when_the_voyage_ends_and_new_voyage_returns() -> void:
	_main.start_voyage(3, 5, 14)
	var runner: VoyageRunner = _main.voyage_scene.runner
	while not runner.voyage.get_state().ended:
		runner.step_once()
	assert_not_null(_main.end_overlay)
	assert_eq(_main.end_overlay.row_cells.size(), 3)
	_main.end_overlay.new_voyage_button.pressed.emit()
	await get_tree().process_frame
	assert_null(_main.end_overlay)
	assert_not_null(_main.start_panel)
	assert_eq(_main.get_child_count(), 1)


func test_every_ship_started_from_the_panel_is_a_sloop() -> void:
	_main.start_voyage(4, 5, 14)
	var ships: Array[Ship] = _main.voyage_scene.runner.voyage.get_state().ships
	assert_eq(ships.size(), 4)
	for ship: Ship in ships:
		assert_eq(ship.ship_class, ShipClass.Kind.SLOOP)


func test_panel_choices_and_touch_targets() -> void:
	var panel: StartPanel = _main.start_panel
	assert_eq(panel.selected_captains(), 4)
	assert_eq(panel.selected_minutes(), 5)
	panel.minute_buttons[2].button_pressed = true
	assert_eq(panel.selected_minutes(), 15)
	for b: Button in [panel.start_button, panel.random_button] + panel.captain_buttons + panel.minute_buttons:
		assert_gte(b.custom_minimum_size.y, 48.0)
		assert_gte(b.custom_minimum_size.x, 48.0)
