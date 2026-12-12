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
	# The rect centre is map tile (15, 5): inside the clamp range, so the exact
	# mapped position shows.
	var rect: Rect2 = _hud.minimap._rect
	_hud.minimap._gui_input(_press_at(rect.get_center()))
	assert_false(_view.camera.is_following())
	assert_eq(_view.camera.position, Vector2(15, 5) * 64.0)
	_hud._process(0.0)
	assert_true(_hud.recentre_button.visible)
	_hud.recentre_button.pressed.emit()
	assert_true(_view.camera.is_following())


func test_minimap_tap_near_the_corner_is_clamped() -> void:
	var rect: Rect2 = _hud.minimap._rect
	_hud.minimap._gui_input(_press_at(rect.position))
	var clamped: Vector2 = CameraClamp.clamp_center(Vector2.ZERO, Vector2i(30, 10),
		_view.camera.get_viewport_rect().size, _view.camera.zoom.x)
	assert_eq(_view.camera.position, clamped)


func _touch(index: int, pressed: bool, at: Vector2) -> InputEventScreenTouch:
	var t := InputEventScreenTouch.new()
	t.index = index
	t.pressed = pressed
	t.position = at
	return t


func _screen_drag(index: int, at: Vector2) -> InputEventScreenDrag:
	var d := InputEventScreenDrag.new()
	d.index = index
	d.position = at
	return d


func test_minimap_touch_press_moves_the_camera_and_release_does_not() -> void:
	var rect: Rect2 = _hud.minimap._rect
	_hud.minimap._gui_input(_touch(0, true, rect.get_center()))
	assert_eq(_view.camera.position, Vector2(15, 5) * 64.0)
	_view.camera.centre_on(Vector2(12, 5))
	_hud.minimap._gui_input(_touch(0, false, rect.get_center()))
	assert_eq(_view.camera.position, Vector2(12, 5) * 64.0)


func test_minimap_screen_drag_moves_the_camera() -> void:
	var rect: Rect2 = _hud.minimap._rect
	_hud.minimap._gui_input(_touch(0, true, rect.get_center()))
	_hud.minimap._gui_input(_screen_drag(0, rect.position + rect.size * Vector2(0.4, 0.5)))
	assert_eq(_view.camera.position, Vector2(12, 5) * 64.0)


func test_minimap_follows_only_the_first_finger() -> void:
	var rect: Rect2 = _hud.minimap._rect
	_hud.minimap._gui_input(_touch(0, true, rect.get_center()))
	_hud.minimap._gui_input(_touch(1, true, rect.position + rect.size * Vector2(0.9, 0.5)))
	_hud.minimap._gui_input(_screen_drag(1, rect.position + rect.size * Vector2(0.9, 0.5)))
	assert_eq(_view.camera.position, Vector2(15, 5) * 64.0, "second finger ignored")
	_hud.minimap._gui_input(_screen_drag(0, rect.position + rect.size * Vector2(0.4, 0.5)))
	assert_eq(_view.camera.position, Vector2(12, 5) * 64.0)
	_hud.minimap._gui_input(_touch(0, false, rect.get_center()))
	_hud.minimap._gui_input(_screen_drag(0, rect.position + rect.size * Vector2(0.6, 0.5)))
	assert_eq(_view.camera.position, Vector2(12, 5) * 64.0, "released finger ignored")


func test_minimap_mouse_release_does_not_move_the_camera() -> void:
	var rect: Rect2 = _hud.minimap._rect
	_hud.minimap._gui_input(_press_at(rect.get_center()))
	_view.camera.centre_on(Vector2(12, 5))
	var release: InputEventMouseButton = _press_at(rect.position)
	release.pressed = false
	_hud.minimap._gui_input(release)
	assert_eq(_view.camera.position, Vector2(12, 5) * 64.0)


func test_minimap_ignores_emulated_mouse_motion() -> void:
	var rect: Rect2 = _hud.minimap._rect
	_hud.minimap._gui_input(_press_at(rect.get_center()))
	var motion := InputEventMouseMotion.new()
	motion.device = InputEvent.DEVICE_ID_EMULATION
	motion.button_mask = MOUSE_BUTTON_MASK_LEFT
	motion.position = rect.position
	_hud.minimap._gui_input(motion)
	assert_eq(_view.camera.position, Vector2(15, 5) * 64.0)


func test_minimap_motion_without_the_left_button_ends_the_drag() -> void:
	var rect: Rect2 = _hud.minimap._rect
	_hud.minimap._gui_input(_press_at(rect.get_center()))
	var motion := InputEventMouseMotion.new()
	motion.position = rect.position
	_hud.minimap._gui_input(motion)  # no button held: the release was lost
	motion.button_mask = MOUSE_BUTTON_MASK_LEFT
	_hud.minimap._gui_input(motion)
	assert_eq(_view.camera.position, Vector2(15, 5) * 64.0)


func test_minimap_a_new_press_of_the_same_finger_recovers_from_a_lost_release() -> void:
	var rect: Rect2 = _hud.minimap._rect
	_hud.minimap._gui_input(_touch(0, true, rect.get_center()))
	_hud.minimap._gui_input(_touch(0, true, rect.position + rect.size * Vector2(0.4, 0.5)))
	assert_eq(_view.camera.position, Vector2(12, 5) * 64.0)


func test_minimap_focus_out_clears_the_drag_state() -> void:
	var rect: Rect2 = _hud.minimap._rect
	_hud.minimap._gui_input(_press_at(rect.get_center()))
	_hud.minimap._gui_input(_touch(0, true, rect.get_center()))
	_hud.minimap.notification(NOTIFICATION_APPLICATION_FOCUS_OUT)
	assert_eq(_hud.minimap._touch_index, -1)
	assert_false(_hud.minimap._mouse_down)
	_hud.minimap._mouse_down = true
	_hud.minimap.notification(NOTIFICATION_WM_WINDOW_FOCUS_OUT)
	assert_false(_hud.minimap._mouse_down)


func test_minimap_motion_without_a_press_on_it_does_not_move_the_view() -> void:
	var motion := InputEventMouseMotion.new()
	motion.button_mask = MOUSE_BUTTON_MASK_LEFT
	motion.position = _hud.minimap._rect.get_center()
	_hud.minimap._gui_input(motion)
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
	var inner: Vector2 = size - Vector2.ONE * 2.0 * Minimap.FRAME
	assert_almost_eq(inner.x / inner.y, 3.0, 0.05)


func test_toast_layer_shows_a_label_that_frees_itself() -> void:
	var label: Label = _hud.toasts.show_toast("Hi", Vector2(3, 3))
	assert_not_null(label)
	assert_eq(_hud.toasts.get_child_count(), 1)
	await wait_seconds(ToastLayer.LIFETIME + 0.4)
	assert_eq(_hud.toasts.get_child_count(), 0)


func test_labels_follow_the_state_after_a_change() -> void:
	var state: VoyageState = _runner.voyage.get_state()
	var captain: Captain = state.get_captain(_runner.player_captain_id)
	var ship: Ship = state.first_ship_of(_runner.player_captain_id)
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
	var rival: Ship = state.first_ship_of(state.captain_for_slot(1).id)
	rival.position = Vector2(25.5, 5.5)
	assert_eq(_hud.minimap.shown_ships().size(), 1)
	rival.position = state.first_ship_of(_runner.player_captain_id).position + Vector2(2, 0)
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
	var ship: Ship = v.get_state().first_ship_of(runner.player_captain_id)
	assert_eq(ship.order_kind, Ship.OrderKind.NONE)
	assert_true(ship.path.is_empty())
	assert_eq(v.get_state().pending.size(), 0)


func test_minimap_textures_use_nearest_filtering() -> void:
	assert_eq(_hud.minimap.texture_filter, CanvasItem.TEXTURE_FILTER_NEAREST)


func _real_scene() -> Dictionary:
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
	var input := VoyageInput.new()
	sub.add_child(input)
	input.setup(runner, view.camera)
	var hud := VoyageHud.new()
	sub.add_child(hud)
	hud.setup(runner, view)
	await wait_process_frames(2)
	return {"sub": sub, "voyage": v, "runner": runner, "view": view, "hud": hud}


func _mouse(sub: SubViewport, pressed: bool, at: Vector2) -> void:
	var e := InputEventMouseButton.new()
	e.button_index = MOUSE_BUTTON_LEFT
	e.pressed = pressed
	e.position = at
	e.global_position = at
	sub.push_input(e)


func _motion(sub: SubViewport, at: Vector2) -> void:
	var e := InputEventMouseMotion.new()
	e.button_mask = MOUSE_BUTTON_MASK_LEFT
	e.position = at
	e.global_position = at
	sub.push_input(e)


func test_a_real_drag_from_the_minimap_out_of_it_clamps_and_sends_no_order() -> void:
	var s: Dictionary = await _real_scene()
	var sub: SubViewport = s["sub"]
	var view: VoyageView = s["view"]
	var hud: VoyageHud = s["hud"]
	var inside: Vector2 = hud.minimap.get_global_rect().get_center()
	_mouse(sub, true, inside)
	_motion(sub, Vector2(1270.0, 400.0))  # far right, off the minimap
	await wait_process_frames(2)
	var local: Vector2 = Vector2(1270.0, 400.0) - hud.minimap.get_global_rect().position
	var wanted: Vector2 = MinimapGeometry.point_to_tile(local, Vector2i(48, 30), hud.minimap._rect)
	assert_true(wanted.x == 48.0 or wanted.y == 30.0 or wanted.y == 0.0, "target is at the map edge")
	var clamped: Vector2 = CameraClamp.clamp_center(wanted * 64.0, Vector2i(48, 30),
		Vector2(1280, 720), view.camera.zoom.x)
	assert_eq(view.camera.position, clamped)
	_mouse(sub, false, Vector2(1270.0, 400.0))
	await wait_process_frames(2)
	assert_eq(view.camera.position, clamped, "release did not move the view")
	var ship: Ship = (s["voyage"] as Voyage).get_state().first_ship_of((s["runner"] as VoyageRunner).player_captain_id)
	assert_eq(ship.order_kind, Ship.OrderKind.NONE)
	assert_eq((s["voyage"] as Voyage).get_state().pending.size(), 0)


func test_a_real_drag_from_the_map_across_the_minimap_leaves_the_camera_alone() -> void:
	var s: Dictionary = await _real_scene()
	var sub: SubViewport = s["sub"]
	var view: VoyageView = s["view"]
	var hud: VoyageHud = s["hud"]
	var centre: Vector2 = hud.minimap.get_global_rect().get_center()
	var start := Vector2(640.0, 400.0)
	assert_false(hud.minimap.get_global_rect().has_point(start))
	_mouse(sub, true, start)
	_motion(sub, centre)
	await wait_process_frames(2)
	var after_drag: Vector2 = view.camera.position
	_motion(sub, centre + Vector2(5.0, 5.0))
	await wait_process_frames(2)
	assert_eq(view.camera.position, after_drag, "only the map's own pan moved the view")
	assert_ne(view.camera.position, Vector2(24, 15) * 64.0, "not centred by the minimap")
	_mouse(sub, false, centre)
	await wait_process_frames(2)
	# A later tap on the map still sends an order.
	var runner: VoyageRunner = s["runner"]
	var ship: Ship = (s["voyage"] as Voyage).get_state().first_ship_of(runner.player_captain_id)
	var target: Vector2 = view.camera.get_viewport_transform() * (Vector2(ship.cell() + Vector2i(6, 0)) * 64.0 + Vector2(32, 32))
	_mouse(sub, true, target)
	_mouse(sub, false, target)
	await wait_process_frames(2)
	assert_gt((s["voyage"] as Voyage).get_state().pending.size(), 0, "a map tap still orders")


func after_each() -> void:
	FogStyle.current = FogStyle.DEFAULT


func test_minimap_fog_uses_the_current_style_colour() -> void:
	FogStyle.current = FogStyle.Kind.CHART
	var hud := VoyageHud.new()
	add_child_autofree(hud)
	hud.setup(_runner, _view)
	var state: VoyageState = _runner.voyage.get_state()
	state.get_captain(_runner.player_captain_id).fog.fill(0)
	hud.minimap._refresh()
	var px: Color = hud.minimap.fog_image().get_pixel(5, 3)
	assert_eq(px.to_html(false), "d9c9a3")
	assert_eq(px.a8, 255)


func test_hud_panels_and_buttons_use_the_panel_style() -> void:
	var recentre := _hud.recentre_button.get_theme_stylebox("normal") as StyleBoxFlat
	assert_eq(recentre.bg_color, PanelStyle.FILL)
	assert_eq(recentre.border_color, PanelStyle.BORDER)
	var found: int = 0
	for node: Node in _hud.find_children("*", "PanelContainer", true, false):
		var box := (node as PanelContainer).get_theme_stylebox("panel") as StyleBoxFlat
		assert_eq(box.bg_color, PanelStyle.FILL)
		assert_eq(box.border_color, PanelStyle.BORDER)
		found += 1
	assert_eq(found, 4)  # timer, status, ranking, ship strip


# --- Ship strip and buy button -------------------------------------------

const HARBOUR_DOCK: Vector2i = Vector2i(5, 8)


## A HUD on a voyage where captain 1 owns a harbour island and its ship stands
## stopped on the dock with `purse` gold.
func _harbour_hud(purse: int) -> Dictionary:
	var m: SeaMap = SimHelpers.map(SimHelpers.empty_sea(12, 12),
		[Vector2i(0, 0), Vector2i(0, 11)] as Array[Vector2i])
	m.islands = [SimHelpers.harbour(1, Vector2i(5, 10), HARBOUR_DOCK)] as Array[IslandSite]
	var v: Voyage = Voyage.create(m, 1, 100.0, [SLOOP, SLOOP] as Array[int])
	v.get_state().get_claim(1).owner = 1
	var ship: Ship = v.get_state().first_ship_of(1)
	ship.position = Vector2(HARBOUR_DOCK) + Vector2(0.5, 0.5)
	ship.purse = purse
	var runner := VoyageRunner.new()
	runner.paused = true
	add_child_autofree(runner)
	runner.setup(v)
	var view := VoyageView.new()
	add_child_autofree(view)
	view.setup(runner, VoyageArt.new())
	var hud := VoyageHud.new()
	add_child_autofree(hud)
	hud.setup(runner, view)
	return {"voyage": v, "runner": runner, "view": view, "hud": hud}


func test_strip_shows_one_button_with_a_single_ship() -> void:
	assert_eq(_hud.strip_box.get_child_count(), 1)


func test_strip_entries_follow_the_fleet_size() -> void:
	var s: Dictionary = _harbour_hud(10)
	var hud: VoyageHud = s["hud"]
	var runner: VoyageRunner = s["runner"]
	var cmd := BuyShipCommand.new()
	cmd.ship_id = runner.selection.selected_id
	assert_true(runner.submit_player(cmd))
	runner.step_once()
	assert_eq(hud.strip_box.get_child_count(), 2)


func test_strip_buttons_are_at_least_64_px() -> void:
	for button: Button in _hud.strip_box.get_children():
		assert_gte(button.get_combined_minimum_size().x, 64.0)
		assert_gte(button.get_combined_minimum_size().y, 64.0)


func test_strip_highlights_the_selected_ship_and_pressing_selects() -> void:
	var s: Dictionary = _harbour_hud(10)
	var hud: VoyageHud = s["hud"]
	var runner: VoyageRunner = s["runner"]
	var cmd := BuyShipCommand.new()
	cmd.ship_id = runner.selection.selected_id
	runner.submit_player(cmd)
	runner.step_once()
	var first: Button = hud.strip_box.get_child(0)
	var second: Button = hud.strip_box.get_child(1)
	var white: Color = (first.get_theme_stylebox("normal") as StyleBoxFlat).border_color
	assert_eq(white, Color.WHITE, "the selected ship is outlined")
	assert_ne((second.get_theme_stylebox("normal") as StyleBoxFlat).border_color, Color.WHITE)
	second.pressed.emit()
	assert_eq(runner.selection.selected_id, int(second.get_meta("ship_id")))
	var now_first: Button = hud.strip_box.get_child(0)
	var now_second: Button = hud.strip_box.get_child(1)
	assert_ne((now_first.get_theme_stylebox("normal") as StyleBoxFlat).border_color, Color.WHITE)
	assert_eq((now_second.get_theme_stylebox("normal") as StyleBoxFlat).border_color, Color.WHITE)
	await wait_process_frames(1)  # the replaced buttons are freed at frame end


func test_pressing_a_strip_button_recentres_the_camera() -> void:
	var s: Dictionary = _harbour_hud(10)
	var hud: VoyageHud = s["hud"]
	var view: VoyageView = s["view"]
	view.camera.pan_by_screen(Vector2(80, 0))
	assert_false(view.camera.is_following())
	(hud.strip_box.get_child(0) as Button).pressed.emit()
	assert_true(view.camera.is_following())


func test_buy_button_is_hidden_away_from_an_own_harbour() -> void:
	assert_false(_hud.buy_button.visible)


func test_buy_button_is_enabled_at_an_own_harbour_with_enough_gold() -> void:
	var hud: VoyageHud = _harbour_hud(FleetRules.SHIP_PRICE)["hud"]
	assert_true(hud.buy_button.visible)
	assert_false(hud.buy_button.disabled)
	assert_eq(hud.buy_button.text, BuyButtonState.text())


func test_buy_button_is_disabled_with_a_reason_when_gold_is_short() -> void:
	var hud: VoyageHud = _harbour_hud(FleetRules.SHIP_PRICE - 1)["hud"]
	assert_true(hud.buy_button.visible)
	assert_true(hud.buy_button.disabled)
	assert_string_contains(hud.buy_button.text, "Need")


func test_buy_button_hides_again_after_the_ship_leaves() -> void:
	var s: Dictionary = _harbour_hud(10)
	var hud: VoyageHud = s["hud"]
	var runner: VoyageRunner = s["runner"]
	runner.voyage.get_state().first_ship_of(1).position = Vector2(1.5, 1.5)
	hud.refresh()
	assert_false(hud.buy_button.visible)


func test_pressing_buy_submits_a_buy_command_for_the_selected_ship() -> void:
	var s: Dictionary = _harbour_hud(10)
	var hud: VoyageHud = s["hud"]
	var runner: VoyageRunner = s["runner"]
	var state: VoyageState = runner.voyage.get_state()
	var buyer: int = runner.selection.selected_id
	hud.buy_button.pressed.emit()
	assert_eq(state.pending.size(), 1)
	var cmd: Command = state.pending[0]
	assert_true(cmd is BuyShipCommand)
	assert_eq(cmd.ship_id, buyer)
	assert_eq(cmd.captain_id, runner.player_captain_id)
	runner.step_once()
	assert_eq(state.ships_of(1).size(), 2)
	assert_eq(state.get_ship(buyer).purse, 10 - FleetRules.SHIP_PRICE)


func test_buy_button_follows_the_selected_ship() -> void:
	var s: Dictionary = _harbour_hud(10)
	var hud: VoyageHud = s["hud"]
	var runner: VoyageRunner = s["runner"]
	var cmd := BuyShipCommand.new()
	cmd.ship_id = runner.selection.selected_id
	runner.submit_player(cmd)
	runner.step_once()
	# The new ship sits next to the dock, not on it, with no gold.
	runner.selection.select(runner.voyage.get_state(), runner.voyage.get_state().ships_of(1)[1].id)
	assert_false(hud.buy_button.visible)
	runner.selection.select(runner.voyage.get_state(), runner.voyage.get_state().ships_of(1)[0].id)
	assert_true(hud.buy_button.visible)


func test_status_panel_shows_the_selected_ships_purse() -> void:
	var s: Dictionary = _harbour_hud(10)
	var hud: VoyageHud = s["hud"]
	var runner: VoyageRunner = s["runner"]
	var cmd := BuyShipCommand.new()
	cmd.ship_id = runner.selection.selected_id
	runner.submit_player(cmd)
	runner.step_once()
	runner.selection.select(runner.voyage.get_state(), runner.voyage.get_state().ships_of(1)[1].id)
	assert_eq(hud._purse_label.text, "Gold on board: 0")


## The HUD in a real 1280 x 720 viewport (corner pinning needs the parent size).
func _hud_at_1280x720(purse: int) -> VoyageHud:
	var sub := SubViewport.new()
	sub.size = Vector2i(1280, 720)
	add_child_autofree(sub)
	var s: Dictionary = _harbour_hud(purse)
	for key: String in ["runner", "view", "hud"]:
		var node: Node = s[key]
		node.get_parent().remove_child(node)
		sub.add_child(node)
	return s["hud"]


func test_buy_button_does_not_overlap_recentre_minimap_or_status_at_1280x720() -> void:
	var hud: VoyageHud = _hud_at_1280x720(10)
	await wait_process_frames(2)
	hud.recentre_button.visible = true
	hud._place_corners()
	var buy: Rect2 = hud.buy_button.get_rect()
	assert_false(buy.intersects(hud.recentre_button.get_rect()))
	assert_false(buy.intersects(hud.minimap.get_rect()))
	assert_false(buy.intersects(hud._status_panel.get_rect()))
	assert_false(buy.intersects(hud._timer_panel.get_rect()))
	assert_true(Rect2(Vector2.ZERO, Vector2(1280, 720)).encloses(buy))
	assert_gte(hud.buy_button.size.y, 48.0)


func test_a_full_strip_stays_clear_of_the_status_panel_at_1280x720() -> void:
	var hud: VoyageHud = _hud_at_1280x720(10)
	await wait_process_frames(2)
	var column: Control = hud.strip_box.get_parent().get_parent()
	for i: int in 2:  # two more ships: the strip's largest size
		var extra := Ship.new()
		extra.id = 100 + i
		extra.captain_id = hud.runner.player_captain_id
		extra.ship_class = SLOOP
		hud.runner.voyage.get_state().ships.append(extra)
	hud.refresh()
	await wait_process_frames(2)
	assert_eq(hud.strip_box.get_child_count(), 3)
	assert_lt(column.get_rect().end.y, hud._status_panel.get_rect().position.y)
	assert_lt(column.get_rect().end.x, hud.buy_button.get_rect().position.x)


func _unlock_all(hud: VoyageHud) -> void:
	hud.runner.voyage.get_state().bonuses[VoyageBonuses.BUYABLE_CLASSES] = \
		["sloop", "brigantine", "galleon"]
	hud.refresh()


func test_bigger_ships_have_no_button_without_a_shipyard() -> void:
	var hud: VoyageHud = _harbour_hud(100)["hud"]
	assert_false(hud.brigantine_button.visible)
	assert_false(hud.galleon_button.visible)


func test_pressing_a_bigger_ships_button_buys_that_class() -> void:
	var s: Dictionary = _harbour_hud(45)
	var hud: VoyageHud = s["hud"]
	var runner: VoyageRunner = s["runner"]
	_unlock_all(hud)
	assert_true(hud.brigantine_button.visible)
	assert_eq(hud.galleon_button.text, BuyButtonState.text("galleon"))
	hud.galleon_button.pressed.emit()
	var state: VoyageState = runner.voyage.get_state()
	assert_eq((state.pending[0] as BuyShipCommand).ship_class, "galleon")
	runner.step_once()
	assert_eq(state.ships_of(1)[1].ship_class, ShipClass.Kind.GALLEON)


func test_stacked_buy_buttons_overlap_nothing_at_1280x720() -> void:
	var hud: VoyageHud = _hud_at_1280x720(10)  # the bigger ships show a second line
	await wait_process_frames(2)
	_unlock_all(hud)
	hud.recentre_button.visible = true
	hud._place_corners()
	var column: Control = hud.strip_box.get_parent().get_parent()
	var others: Array[Control] = [hud.recentre_button, hud.minimap, hud._status_panel,
		hud._timer_panel, hud.new_voyage_button, column]
	var buys: Array[Button] = [hud.buy_button, hud.brigantine_button, hud.galleon_button]
	for buy: Button in buys:
		assert_true(buy.visible)
		assert_gte(buy.size.y, 48.0)
		assert_true(Rect2(Vector2.ZERO, Vector2(1280, 720)).encloses(buy.get_rect()))
		for other: Control in others:
			assert_false(buy.get_rect().intersects(other.get_rect()))
	assert_lt(hud.brigantine_button.get_rect().end.y, hud.buy_button.position.y)
	assert_lt(hud.galleon_button.get_rect().end.y, hud.brigantine_button.position.y)


func test_minimap_draws_every_own_ship() -> void:
	var s: Dictionary = _harbour_hud(10)
	var runner: VoyageRunner = s["runner"]
	var cmd := BuyShipCommand.new()
	cmd.ship_id = runner.selection.selected_id
	runner.submit_player(cmd)
	runner.step_once()
	var mine: int = 0
	for ship: Ship in (s["hud"] as VoyageHud).minimap.shown_ships():
		if ship.captain_id == runner.player_captain_id:
			mine += 1
	assert_eq(mine, 2)
