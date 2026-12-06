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


func _press_at(local: Vector2) -> InputEventMouseButton:
	var press := InputEventMouseButton.new()
	press.button_index = MOUSE_BUTTON_LEFT
	press.pressed = true
	press.position = local
	return press


func test_minimap_tap_moves_the_camera_there_and_stops_following() -> void:
	var rect: Rect2 = _hud.minimap._rect
	_hud.minimap._gui_input(_press_at(rect.position + rect.size * 0.25))
	assert_false(_view.camera.is_following())
	var expected: Vector2 = Vector2(30, 10) * 0.25 * 64.0
	var clamped: Vector2 = CameraClamp.clamp_center(expected, Vector2i(30, 10),
		_view.camera.get_viewport_rect().size, _view.camera.zoom.x)
	assert_eq(_view.camera.position, clamped)
	_hud._process(0.0)
	assert_true(_hud.recentre_button.visible)
	_hud.recentre_button.pressed.emit()
	assert_true(_view.camera.is_following())


func test_minimap_drag_keeps_moving_the_view() -> void:
	var rect: Rect2 = _hud.minimap._rect
	_hud.minimap._gui_input(_press_at(rect.position + rect.size * 0.5))
	var first: Vector2 = _view.camera.position
	var drag := InputEventMouseMotion.new()
	drag.button_mask = MOUSE_BUTTON_MASK_LEFT
	drag.position = rect.position + rect.size * Vector2(0.9, 0.5)
	_hud.minimap._gui_input(drag)
	assert_gt(_view.camera.position.x, first.x)


func test_minimap_hover_without_a_button_does_not_move_the_view() -> void:
	var hover := InputEventMouseMotion.new()
	hover.position = Vector2(10, 10)
	_hud.minimap._gui_input(hover)
	assert_true(_view.camera.is_following())


func test_minimap_ignores_emulated_mouse_events() -> void:
	var press: InputEventMouseButton = _press_at(Vector2(10, 10))
	press.device = InputEvent.DEVICE_ID_EMULATION
	_hud.minimap._gui_input(press)
	assert_true(_view.camera.is_following())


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
	assert_false(view.camera.is_following(), "the tap moved the camera off the ship")
	# A tap that leaked to the map would order and recentre, so following would resume.
	var ship: Ship = v.get_state().get_ship(runner.player_captain_id)
	assert_eq(ship.order_kind, Ship.OrderKind.NONE)
	assert_true(ship.path.is_empty())
	assert_eq(v.get_state().pending.size(), 0)


func test_minimap_textures_use_nearest_filtering() -> void:
	assert_eq(_hud.minimap.texture_filter, CanvasItem.TEXTURE_FILTER_NEAREST)
