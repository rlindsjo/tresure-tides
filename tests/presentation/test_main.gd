extends GutTest
## The playtest flow: start panel -> voyage -> new voyage -> voyage, no leaks,
## and start panel -> harbour -> start panel with the save file.

var _main: Main
var _dir: String = ""


func before_each() -> void:
	_dir = "user://test_main_%d" % Time.get_ticks_usec()
	_main = _new_main()


func after_each() -> void:
	var d := DirAccess.open(_dir)
	if d == null:
		return
	for f in d.get_files():
		d.remove(f)
	DirAccess.remove_absolute(_dir)


## A Main that saves into the test folder, never into the real user:// save.
func _new_main() -> Main:
	var main := Main.new()
	main.save_dir = _dir
	add_child_autofree(main)
	return main


## The first enabled "Build" button of the open harbour panel.
func _build_button() -> Button:
	for node: Node in _main.harbour_screen.find_children("*", "Button", true, false):
		var button: Button = node
		if button.text.begins_with("Build") and not button.disabled:
			return button
	return null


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
	for b: Button in [panel.start_button, panel.random_button, panel.harbour_button] \
			+ panel.captain_buttons + panel.minute_buttons:
		assert_gte(b.custom_minimum_size.y, 48.0)
		assert_gte(b.custom_minimum_size.x, 48.0)


func test_harbour_button_opens_the_harbour() -> void:
	_main.start_panel.harbour_button.pressed.emit()
	await get_tree().process_frame
	assert_not_null(_main.harbour_screen)
	assert_null(_main.start_panel)
	assert_eq(_main.get_child_count(), 1)
	assert_gte(_main.harbour_screen.back_button.custom_minimum_size.y, 48.0)


func test_back_returns_to_the_start_panel_without_extra_nodes() -> void:
	var before: int = Performance.get_monitor(Performance.OBJECT_NODE_COUNT) as int
	for i: int in 2:
		_main.start_panel.harbour_button.pressed.emit()
		await get_tree().process_frame
		_main.harbour_screen.back_button.pressed.emit()
		await get_tree().process_frame
		await get_tree().process_frame
		assert_null(_main.harbour_screen)
		assert_not_null(_main.start_panel)
		assert_eq(_main.get_child_count(), 1)
	assert_eq(Performance.get_monitor(Performance.OBJECT_NODE_COUNT) as int, before)


func test_a_build_in_the_panel_is_saved_and_loaded_by_a_new_main() -> void:
	_main.show_harbour()
	_main.harbour_screen.select_plot(1)
	var button: Button = _build_button()
	assert_not_null(button)
	button.pressed.emit()
	assert_eq(_main.harbour.state.buildings.size(), 2)
	var stored: SaveResult = SaveStore.new(_dir).load()
	assert_eq((stored.data["harbour"]["buildings"] as Dictionary).size(), 2, "written at once")
	var again: Main = _new_main()
	assert_eq(again.harbour.state.to_dict(), _main.harbour.state.to_dict())


func test_pause_and_quit_write_the_save() -> void:
	for what: int in [Node.NOTIFICATION_APPLICATION_PAUSED, Node.NOTIFICATION_WM_CLOSE_REQUEST]:
		_main.harbour.state.gold += 1
		_main.notification(what)
		var stored: SaveResult = SaveStore.new(_dir).load()
		assert_eq(stored.data["harbour"]["gold"], _main.harbour.state.gold)


func test_a_build_finished_while_away_shows_when_the_harbour_opens() -> void:
	var lumber := HarbourBuilding.new()
	lumber.id = BuildingData.LUMBER_CAMP
	lumber.plot = 1
	lumber.upgrade_to = 1
	lumber.ready_at = 100
	_main.harbour.state.buildings[lumber.id] = lumber
	_main.show_harbour()
	assert_eq(lumber.level, 1)


func test_collecting_in_the_panel_writes_the_save_at_once() -> void:
	var lumber := HarbourBuilding.new()
	lumber.id = BuildingData.LUMBER_CAMP
	lumber.plot = 1
	lumber.level = 1
	lumber.since = 1000
	_main.harbour.state.buildings[lumber.id] = lumber
	_main.harbour.state.last_seen = 1000
	var wood_before: int = _main.harbour.state.wood
	_main.show_harbour()
	_main.harbour_screen.select_plot(1)
	var button: Button = null
	for node: Node in _main.harbour_screen.find_children("*", "Button", true, false):
		if (node as Button).text.begins_with("Collect ") and not (node as Button).disabled:
			button = node
	assert_not_null(button)
	button.pressed.emit()
	assert_gt(_main.harbour.state.wood, wood_before)
	var stored: SaveResult = SaveStore.new(_dir).load()
	assert_eq(stored.data["harbour"]["wood"], _main.harbour.state.wood, "written at once")


# --- Voyages and the harbour ----------------------------------------------

## Gives the harbour a lighthouse 1, shipyard 2 and tavern 1, plus `fish`.
func _upgrade_harbour(fish: int) -> void:
	var plot: int = 1
	for entry: Array in [[BuildingData.LIGHTHOUSE, 1], [BuildingData.SHIPYARD, 2],
			[BuildingData.TAVERN, 1]]:
		var building := HarbourBuilding.new()
		building.id = entry[0]
		building.level = entry[1]
		building.plot = plot
		plot += 1
		_main.harbour.state.buildings[building.id] = building
	_main.harbour.state.fish = fish


func _run_to_end() -> void:
	var runner: VoyageRunner = _main.voyage_scene.runner
	while not runner.voyage.get_state().ended:
		runner.step_once()


func test_the_harbours_bonuses_change_the_voyage() -> void:
	_upgrade_harbour(5)
	_main.start_voyage(3, 5, 14)
	var bonuses: Dictionary = _main.voyage_scene.runner.voyage.get_state().bonuses
	assert_eq(bonuses[VoyageBonuses.VISION_BONUS], 1)
	assert_eq(bonuses[VoyageBonuses.BUYABLE_CLASSES], ["sloop", "brigantine"])
	assert_eq(bonuses[VoyageBonuses.RELOAD_PERCENT], 90)
	assert_eq(_main.harbour.state.fish, 3, "a sprint crew eats 2 fish")
	var stored: SaveResult = SaveStore.new(_dir).load()
	assert_eq(stored.data["profile"]["voyages_played"], 1)
	assert_eq(stored.data["harbour"]["fish"], 3)


func test_the_end_of_a_voyage_credits_the_harbour_and_saves() -> void:
	_upgrade_harbour(5)
	_main.start_voyage(3, 5, 14)
	var state: VoyageState = _main.voyage_scene.runner.voyage.get_state()
	var player: Captain = state.captain_for_slot(0)
	player.banked_gold = 8
	player.banked_wood = 3
	player.banked_fish = 2
	_run_to_end()
	var row: Dictionary = VoyageResult.from_state(state).row_for(player.id)
	var harbour: HarbourState = _main.harbour.state
	assert_eq([harbour.gold, harbour.wood, harbour.fish],
		[20 + row["gold"] + row["bonus"], 10 + row["wood"], 3 + row["fish"]])
	assert_eq(harbour.last_credited_serial, 1)
	var label: String = _main.end_overlay.credit_label.text
	assert_string_contains(label, "+%d gold" % (row["gold"] + row["bonus"]))
	assert_string_contains(label, "(crew ate 2 fish)")
	assert_eq(SaveStore.new(_dir).load().data["harbour"]["gold"], harbour.gold)


func test_each_voyage_of_a_session_is_credited() -> void:
	for i: int in 2:
		if i > 0:
			_main.end_overlay.new_voyage_button.pressed.emit()
			await get_tree().process_frame
		_main.start_voyage(3, 5, 14)
		var state: VoyageState = _main.voyage_scene.runner.voyage.get_state()
		state.captain_for_slot(0).banked_wood = 7
		var wood_before: int = _main.harbour.state.wood
		_run_to_end()
		assert_eq(_main.harbour.state.wood,
			wood_before + state.captain_for_slot(0).banked_wood)
		assert_eq(_main.harbour.state.last_credited_serial, i + 1)
		assert_not_null(_main.end_overlay.credit_label)


func test_the_overlay_harbour_button_opens_the_harbour() -> void:
	_main.start_voyage(3, 5, 14)
	_run_to_end()
	_main.end_overlay.harbour_button.pressed.emit()
	await get_tree().process_frame
	await get_tree().process_frame
	assert_not_null(_main.harbour_screen)
	assert_null(_main.end_overlay)
	assert_null(_main.voyage_scene)
	assert_eq(_main.get_child_count(), 1)


func test_an_abandoned_voyage_credits_nothing() -> void:
	_main.start_voyage(3, 5, 14)
	_main.voyage_scene.runner.voyage.get_state().captain_for_slot(0).banked_gold = 8
	_main.voyage_scene.hud.new_voyage_button.pressed.emit()
	assert_eq(_main.harbour.state.gold, 20)
	assert_eq(_main.harbour.state.last_credited_serial, 0)


func test_resuming_on_the_harbour_shows_what_happened_while_away() -> void:
	_main.show_harbour()
	assert_false(_main.harbour_screen.away_panel.visible)
	var now: int = HarbourScreen.system_now()
	var tavern := HarbourBuilding.new()
	tavern.id = BuildingData.TAVERN
	tavern.plot = 1
	tavern.upgrade_to = 1
	tavern.ready_at = now - 100
	_main.harbour.state.last_seen = 0
	_main.harbour.state.buildings[tavern.id] = tavern
	_main.harbour.pause(now - 3600)
	_main.notification(Node.NOTIFICATION_APPLICATION_RESUMED)
	assert_true(_main.harbour_screen.away_panel.visible)


func test_a_voyage_that_cannot_be_created_costs_nothing() -> void:
	_upgrade_harbour(5)
	_main.start_voyage(2, 5, 14)  # maps need 3 or 4 captains
	assert_null(_main.voyage_scene)
	assert_not_null(_main.start_panel)
	assert_eq(_main.harbour.state.fish, 5)
	assert_false(FileAccess.file_exists(_dir.path_join(SaveStore.FILE)))
