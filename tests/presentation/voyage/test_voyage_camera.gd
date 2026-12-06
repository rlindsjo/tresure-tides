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


func test_overview_there_and_back_restores_zoom_and_centre() -> void:
	_cam.zoom_about(1.5, Vector2(100, 100))
	_cam.pan_by_screen(Vector2(40, 20))
	var zoom_before: float = _cam.zoom.x
	var pos_before: Vector2 = _cam.position
	_cam.overview(true)
	assert_true(_cam.is_overview())
	assert_lt(_cam.zoom.x, zoom_before)
	_cam.overview(false)
	assert_false(_cam.is_overview())
	assert_eq(_cam.zoom.x, zoom_before)
	assert_eq(_cam.position, pos_before)
	assert_false(_cam.is_following())


func test_recentre_from_overview_leaves_it_and_follows() -> void:
	_cam.pan_by_screen(Vector2(50, 0))
	_cam.overview(true)
	_cam.recentre()
	assert_false(_cam.is_overview())
	assert_true(_cam.is_following())
	assert_eq(_cam.position, Vector2(20.5, 15.5) * 64.0)


func test_drag_overview_then_recentre_ends_up_following() -> void:
	_cam.pan_by_screen(Vector2(50, 0))
	_cam.overview(true)
	_cam.recentre()
	assert_true(_cam.is_following())
	assert_eq(_cam.zoom.x, 1.0)


func test_overview_ignores_dragging() -> void:
	_cam.overview(true)
	var pos: Vector2 = _cam.position
	_cam.pan_by_screen(Vector2(500, 500))
	assert_eq(_cam.position, pos)


func test_overview_with_inset_zooms_out_and_stays_unclamped() -> void:
	_cam.overview_inset = Vector2(160.0, 100.0)
	_cam.overview(true)
	var expected_zoom: float = CameraClamp.overview_zoom(Vector2i(40, 30), _cam.get_viewport_rect().size, _cam.overview_inset)
	assert_almost_eq(_cam.zoom.x, expected_zoom, 0.0001)
	assert_eq(_cam.position, CameraClamp.overview_center(Vector2i(40, 30), _cam.zoom.x, _cam.overview_inset))
	# The view is wider than the map bounds, so a clamp would pull the centre back.
	var clamped: Vector2 = CameraClamp.clamp_center(_cam.position, Vector2i(40, 30), _cam.get_viewport_rect().size, _cam.zoom.x)
	assert_ne(_cam.position, clamped, "overview must skip the clamp")


func test_overview_inset_zero_is_the_plain_fit() -> void:
	_cam.overview(true)
	assert_almost_eq(_cam.zoom.x, CameraClamp.fit_zoom(Vector2i(40, 30), _cam.get_viewport_rect().size), 0.0001)
	assert_eq(_cam.position, Vector2(40, 30) * 32.0)
