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


func test_labels_follow_the_state_after_a_change() -> void:
	var state: VoyageState = _runner.voyage.get_state()
	var captain: Captain = state.get_captain(_runner.player_captain_id)
	var ship: Ship = state.get_ship(_runner.player_captain_id)
	captain.banked_gold = 5
	captain.banked_wood = 2
	captain.banked_fish = 1
	ship.purse = 9
	ship.cargo = ["fish"] as Array[String]
	state.tick = 100
	_hud.refresh()
	assert_eq(_hud._banked_label.text, "Banked: 5 gold, 2 wood, 1 fish  (total 8)")
	assert_eq(_hud._purse_label.text, "Gold on board: 9")
	assert_eq(_hud._timer_label.text, HudFormat.time_text(state.duration_ticks, 100))
	assert_eq(_hud._cargo_row.get_child_count(), 3)
	assert_true(_hud._cargo_row.get_child(0) is TextureRect)
	assert_true(_hud._cargo_row.get_child(1) is Panel)
	assert_true(_hud._ranking_box.get_child(0).get_child(1).text.contains("You"))


func test_ranking_shows_the_leader_first() -> void:
	var state: VoyageState = _runner.voyage.get_state()
	state.captain_for_slot(1).banked_gold = 20
	_hud.refresh()
	var first: Label = _hud._ranking_box.get_child(0).get_child(1)
	assert_true(first.text.contains("Rival"))
	assert_true(first.text.contains("20"))


func test_the_overview_keeps_the_top_panels_clear() -> void:
	assert_gt(_view.camera.overview_inset.x, 150.0)
	assert_gt(_view.camera.overview_inset.y, 130.0)


func test_minimap_hides_rivals_outside_vision() -> void:
	var state: VoyageState = _runner.voyage.get_state()
	var rival: Ship = state.get_ship(state.captain_for_slot(1).id)
	rival.position = Vector2(25.5, 5.5)
	assert_eq(_hud.minimap.shown_ships().size(), 1)
	rival.position = state.get_ship(_runner.player_captain_id).position + Vector2(2, 0)
	assert_eq(_hud.minimap.shown_ships().size(), 2)


func test_minimap_fog_covers_unexplored_tiles_only() -> void:
	var state: VoyageState = _runner.voyage.get_state()
	var player: Captain = state.get_captain(_runner.player_captain_id)
	player.fog.fill(0)
	player.fog[3 * state.map.width + 4] = 1
	_hud.minimap._refresh()
	var img: Image = _hud.minimap.fog_image()
	assert_eq(img.get_pixel(4, 3).a8, 0)
	assert_eq(img.get_pixel(5, 3).a8, 255)


func test_minimap_shows_known_treasure_under_fog() -> void:
	var state: VoyageState = _runner.voyage.get_state()
	var spot := TreasureSpot.new()
	spot.id = 1
	spot.tile = Vector2i(25, 8)
	state.treasure.append(spot)
	var player: Captain = state.get_captain(_runner.player_captain_id)
	player.fog.fill(0)
	player.known_treasure.append(1)
	_hud.minimap._refresh()
	var kinds: Array = _hud.minimap.shown_items().map(func(i: Dictionary) -> String: return i["kind"])
	assert_has(kinds, LootVisibility.TREASURE)
	assert_eq(_hud.minimap.fog_image().get_pixel(25, 8).a8, 255)


func test_a_real_tap_on_the_minimap_is_consumed_and_sends_no_order() -> void:
	var sub := SubViewport.new()
	sub.size = Vector2i(1280, 720)
	sub.handle_input_locally = true
	add_child_autofree(sub)
	var v: Voyage = SimHelpers.voyage(SimHelpers.empty_sea(48, 30),
		[Vector2i(2, 2), Vector2i(20, 2)] as Array[Vector2i], [SLOOP, SLOOP] as Array[int])
	var runner := VoyageRunner.new()
	runner.paused = true
	sub.add_child(runner)
	runner.setup(v)
	var view := VoyageView.new()
	sub.add_child(view)
	view.setup(runner, VoyageArt.new())
	var hud := VoyageHud.new()
	sub.add_child(hud)
	hud.setup(runner, view)
	await wait_process_frames(2)
	var at: Vector2 = hud.minimap.get_global_rect().get_center()
	for pressed: bool in [true, false]:
		var e := InputEventMouseButton.new()
		e.button_index = MOUSE_BUTTON_LEFT
		e.pressed = pressed
		e.position = at
		e.global_position = at
		sub.push_input(e)
	await wait_process_frames(2)
	assert_true(view.camera.is_overview(), "the tap toggled the overview")
	# A tap that leaked to the map would order and recentre, ending the overview.
	for pressed: bool in [true, false]:
		var e2 := InputEventMouseButton.new()
		e2.button_index = MOUSE_BUTTON_LEFT
		e2.pressed = pressed
		e2.position = at
		e2.global_position = at
		sub.push_input(e2)
	await wait_process_frames(2)
	assert_false(view.camera.is_overview(), "second tap toggled it back")
	var ship: Ship = v.get_state().get_ship(runner.player_captain_id)
	assert_eq(ship.order_kind, Ship.OrderKind.NONE)
	assert_true(ship.path.is_empty())
	assert_eq(v.get_state().pending.size(), 0)


func test_minimap_textures_use_nearest_filtering() -> void:
	assert_eq(_hud.minimap.texture_filter, CanvasItem.TEXTURE_FILTER_NEAREST)
