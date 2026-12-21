extends GutTest

var _runner: VoyageRunner


func before_each() -> void:
	var rows: Array[String] = SimHelpers.empty_sea(20, 5)
	var v: Voyage = SimHelpers.voyage(rows, [Vector2i(1, 2)] as Array[Vector2i],
		[ShipClass.Kind.SLOOP] as Array[int])
	_runner = VoyageRunner.new()
	add_child_autofree(_runner)
	_runner.setup(v)


func _ship_id() -> int:
	return _runner.selection.selected_id


func _markers() -> Array[DestinationMarker.Marker]:
	return DestinationMarker.markers(_runner.voyage.get_state(), _runner.player_captain_id,
			_runner.selection.selected_id)


func test_no_order_gives_no_marker() -> void:
	assert_eq(_markers().size(), 0)


func test_sail_order_marks_the_centre_of_the_last_path_cell() -> void:
	assert_true(_runner.submit_player(SimHelpers.sail(_runner.voyage, _runner.player_captain_id, 0, Vector2i(10, 2))))
	_runner.step_once()
	var found: Array[DestinationMarker.Marker] = _markers()
	assert_eq(found.size(), 1)
	assert_eq(found[0].ship_id, _ship_id())
	assert_eq(found[0].position, Vector2(10.5, 2.5) * 64.0)
	assert_true(found[0].selected)


func test_cancelling_removes_the_marker() -> void:
	_runner.submit_player(SimHelpers.sail(_runner.voyage, _runner.player_captain_id, 0, Vector2i(10, 2)))
	_runner.step_once()
	var cancel := CancelCommand.new()
	cancel.ship_id = _ship_id()
	_runner.submit_player(cancel)
	_runner.step_once()
	assert_eq(_markers().size(), 0)


func test_work_order_marks_the_planned_stop_not_the_path_end() -> void:
	var ship: Ship = _runner.voyage.get_state().get_ship(_ship_id())
	ship.work = WorkPlan.new()
	ship.work.stop = Vector2i(6, 1)
	ship.path = [Vector2i(2, 2), Vector2i(9, 4)] as Array[Vector2i]
	assert_eq(DestinationMarker.destination(ship), Vector2(6.5, 1.5) * 64.0)


func test_no_marker_once_the_ship_is_at_its_stop() -> void:
	var ship: Ship = _runner.voyage.get_state().get_ship(_ship_id())
	ship.work = WorkPlan.new()
	ship.work.stop = ship.cell()
	assert_null(DestinationMarker.destination(ship))


func test_selected_ship_marker_is_flagged_and_drawn_last() -> void:
	var second: Ship = SimHelpers.add_ship(_runner.voyage, _runner.player_captain_id, Vector2i(3, 3))
	var first_id: int = _ship_id()
	for id: int in [first_id, second.id]:
		var cmd: SailToCommand = SimHelpers.sail(_runner.voyage, _runner.player_captain_id, 0, Vector2i(12, 3))
		cmd.ship_id = id
		assert_true(_runner.submit_player(cmd))
	_runner.step_once()
	var found: Array[DestinationMarker.Marker] = _markers()
	assert_eq(found.size(), 2)
	assert_eq(found[0].ship_id, second.id)
	assert_false(found[0].selected)
	assert_eq(found[1].ship_id, first_id)
	assert_true(found[1].selected)
	_runner.selection.select(_runner.voyage.get_state(), second.id)
	assert_eq(_markers()[1].ship_id, second.id)
