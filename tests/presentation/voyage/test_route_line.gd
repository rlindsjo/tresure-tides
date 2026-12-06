extends GutTest

var _runner: VoyageRunner
var _route: RouteLine


func before_each() -> void:
	var rows: Array[String] = SimHelpers.empty_sea(20, 5)
	var v: Voyage = SimHelpers.voyage(rows, [Vector2i(1, 2)] as Array[Vector2i],
		[ShipClass.Kind.SLOOP] as Array[int])
	_runner = VoyageRunner.new()
	add_child_autofree(_runner)
	_runner.setup(v)
	_route = RouteLine.new()
	add_child_autofree(_route)
	_route.setup(_runner)


func test_no_path_gives_no_points() -> void:
	assert_eq(_route.route_points().size(), 0)


func test_route_runs_from_the_ship_through_the_path_cell_centres() -> void:
	assert_true(_runner.submit_player(SimHelpers.sail(_runner.voyage, _runner.player_captain_id, 0, Vector2i(10, 2))))
	_runner.step_once()
	var pts: PackedVector2Array = _route.route_points()
	assert_gt(pts.size(), 1)
	assert_eq(pts[0], _runner.smoothed_position(_runner.player_captain_id) * 64.0)
	assert_eq(pts[pts.size() - 1], Vector2(10.5, 2.5) * 64.0)


func test_cancelling_empties_the_route() -> void:
	_runner.submit_player(SimHelpers.sail(_runner.voyage, _runner.player_captain_id, 0, Vector2i(10, 2)))
	_runner.step_once()
	var cancel := CancelCommand.new()
	cancel.ship_id = _runner.voyage.get_state().first_ship_of(_runner.player_captain_id).id
	_runner.submit_player(cancel)
	_runner.step_once()
	assert_eq(_route.route_points().size(), 0)
