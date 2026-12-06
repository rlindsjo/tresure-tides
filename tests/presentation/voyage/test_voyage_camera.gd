extends GutTest

const SLOOP: int = ShipClass.Kind.SLOOP

var _runner: VoyageRunner
var _cam: VoyageCamera


func before_each() -> void:
	var rows: Array[String] = SimHelpers.empty_sea(40, 30)
	var v: Voyage = SimHelpers.voyage(rows, [Vector2i(20, 15)] as Array[Vector2i],
		[SLOOP] as Array[int])
	SimHelpers.put(v, v.get_state().captain_for_slot(0).id, Vector2i(20, 15))
	_runner = VoyageRunner.new()
	add_child_autofree(_runner)
	_runner.setup(v)
	_cam = VoyageCamera.new()
	add_child_autofree(_cam)
	_cam.setup(_runner)


func test_it_starts_following_the_player() -> void:
	assert_true(_cam.is_following())
	assert_eq(_cam.position, Vector2(20.5, 15.5) * 64.0)


func test_a_drag_stops_following() -> void:
	_cam.pan_by_screen(Vector2(100, 0))
	assert_false(_cam.is_following())


func test_dragging_moves_the_view_the_opposite_way() -> void:
	var before: Vector2 = _cam.position
	_cam.pan_by_screen(Vector2(64, 0))
	assert_almost_eq(_cam.position.x, before.x - 64.0, 0.01)


func test_recentre_follows_again() -> void:
	_cam.pan_by_screen(Vector2(300, 300))
	_cam.recentre()
	assert_true(_cam.is_following())
	assert_eq(_cam.position, Vector2(20.5, 15.5) * 64.0)


func test_zooming_stops_following_and_is_limited() -> void:
	_cam.zoom_about(100.0, Vector2(10, 10))
	assert_eq(_cam.zoom.x, 2.0)
	assert_false(_cam.is_following())
	_cam.zoom_about(0.0001, Vector2(10, 10))
	assert_eq(_cam.zoom.x, 0.5)


func test_look_at_tile_centres_the_view_and_stops_following() -> void:
	_cam.look_at_tile(Vector2(10.0, 8.0))
	assert_false(_cam.is_following())
	assert_eq(_cam.position, Vector2(10.0, 8.0) * 64.0)


func test_look_at_tile_is_clamped_to_the_map_bounds() -> void:
	_cam.look_at_tile(Vector2(0.0, 0.0))
	var clamped: Vector2 = CameraClamp.clamp_center(Vector2.ZERO, Vector2i(40, 30),
		_cam.get_viewport_rect().size, _cam.zoom.x)
	assert_eq(_cam.position, clamped)
	assert_gt(_cam.position.x, 0.0, "the view may not leave the map plus margin")


func test_recentre_after_look_at_tile_follows_the_ship_again() -> void:
	_cam.look_at_tile(Vector2(5.0, 5.0))
	_cam.recentre()
	assert_true(_cam.is_following())
	assert_eq(_cam.position, Vector2(20.5, 15.5) * 64.0)
