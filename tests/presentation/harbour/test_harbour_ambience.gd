extends GutTest
## HarbourAmbience: gulls and cloud shadow stay clear of the counters panel.

## The counters panel of HarbourView._draw_counters (three lines).
const PANEL: Rect2 = Rect2(12.0, 12.0, 150.0, 68.0)
## Wing tip plus line width, or the shadow's offset below the gull.
const GULL_REACH: float = 20.0


func test_harbour_view_has_the_ambience_child() -> void:
	var view: HarbourView = autofree(HarbourView.new())
	var ambience: Node = view.get_node_or_null("Ambience")
	assert_true(ambience is HarbourAmbience)
	assert_eq((ambience as HarbourAmbience).visible, ViewConstants.AMBIENCE_ENABLED)


func test_gulls_are_capped() -> void:
	assert_lte(HarbourAmbience.GULL_ANCHORS.size(), AmbienceMotion.MAX_GULLS)


func test_gull_orbits_never_reach_the_counters_panel() -> void:
	var reach: float = AmbienceMotion.GULL_RADIUS_MAX * HarbourAmbience.ORBIT_SCALE + GULL_REACH
	for anchor: Vector2 in HarbourAmbience.GULL_ANCHORS:
		var closest: Vector2 = anchor.clamp(PANEL.position, PANEL.end)
		assert_gt(anchor.distance_to(closest), reach, str(anchor))


func test_cloud_lane_is_below_the_counters_panel() -> void:
	assert_gt(HarbourAmbience.CLOUD_Y - HarbourAmbience.CLOUD_RADIUS.y, PANEL.end.y)


func test_cloud_is_deterministic_and_wraps() -> void:
	for tick in range(0, 40000, 137):
		var t: float = AmbienceMotion.time_from_tick(tick)
		var c: Vector2 = HarbourAmbience.cloud_center(t)
		assert_eq(c, HarbourAmbience.cloud_center(t))
		assert_between(c.x, -HarbourAmbience.CLOUD_MARGIN, HarbourLayout.SIZE.x + HarbourAmbience.CLOUD_MARGIN)
