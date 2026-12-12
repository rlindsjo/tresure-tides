extends GutTest


func test_every_plot_is_inside_the_design_space() -> void:
	for i: int in BuildingData.PLOT_COUNT:
		assert_true(Rect2(Vector2.ZERO, HarbourLayout.SIZE).encloses(HarbourLayout.plot_rect(i)), "plot %d" % i)


func test_plot_rects_do_not_overlap() -> void:
	for i: int in BuildingData.PLOT_COUNT:
		for j: int in range(i + 1, BuildingData.PLOT_COUNT):
			assert_false(HarbourLayout.plot_rect(i).intersects(HarbourLayout.plot_rect(j)), "%d vs %d" % [i, j])


func test_plot_centres_lie_on_the_island() -> void:
	for i: int in BuildingData.PLOT_COUNT:
		var d: Vector2 = (HarbourLayout.plot_center(i) - HarbourLayout.ISLAND_CENTER) / HarbourLayout.ISLAND_RADIUS
		assert_lt(d.length(), 1.0, "plot %d" % i)


func test_plot_at_finds_each_plot_by_its_centre_and_misses_the_sea() -> void:
	for i: int in BuildingData.PLOT_COUNT:
		assert_eq(HarbourLayout.plot_at(HarbourLayout.plot_center(i)), i)
	assert_eq(HarbourLayout.plot_at(Vector2(5.0, 5.0)), -1)


func test_fit_scales_uniformly_and_centres_the_design_space() -> void:
	var window: Transform2D = HarbourLayout.fit(Vector2(1280.0, 720.0))
	assert_almost_eq(window.get_scale(), Vector2(1.2, 1.2), Vector2(0.001, 0.001))
	assert_almost_eq(window.origin, Vector2(64.0, 0.0), Vector2(0.001, 0.001))
	var tall: Transform2D = HarbourLayout.fit(Vector2(960.0, 800.0))
	assert_almost_eq(tall.get_scale(), Vector2.ONE, Vector2(0.001, 0.001))
	assert_almost_eq(tall.origin, Vector2(0.0, 100.0), Vector2(0.001, 0.001))


func test_label_shows_the_level_and_the_target_while_building() -> void:
	var b := HarbourBuilding.new()
	b.id = BuildingData.TAVERN
	b.level = 1
	assert_eq(HarbourLayout.label_for(b), "Tavern Lv 1")
	b.upgrade_to = 2
	b.ready_at = 50
	assert_eq(HarbourLayout.label_for(b), "Tavern Lv 1 > 2")


func test_storeys_is_zero_for_first_construction_and_capped_at_three() -> void:
	var b := HarbourBuilding.new()
	b.id = BuildingData.DOCK
	assert_eq(HarbourLayout.storeys(b), 0)
	b.level = 3
	assert_eq(HarbourLayout.storeys(b), 3)


func test_counter_lines_list_gold_wood_fish() -> void:
	var s := HarbourState.new_game()
	s.gold = 20
	s.wood = 10
	s.fish = 0
	assert_eq(HarbourLayout.counter_lines(s), ["Gold 20", "Wood 10", "Fish 0"] as Array[String])


func test_every_building_id_has_a_name() -> void:
	for id: String in BuildingData.IDS:
		assert_true(HarbourLayout.NAMES.has(id), id)


func test_view_draws_a_full_state_without_changing_it() -> void:
	var s := HarbourState.new_game()
	for pair: Array in [[BuildingData.SHIPYARD, 1, 1], [BuildingData.LIGHTHOUSE, 2, 0],
			[BuildingData.LUMBER_CAMP, 3, 3], [BuildingData.FISHERY, 4, 2],
			[BuildingData.MAP_MAKER, 5, 1], [BuildingData.TAVERN, 6, 2]]:
		var b := HarbourBuilding.new()
		b.id = pair[0]
		b.plot = pair[1]
		b.level = pair[2]
		s.buildings[b.id] = b
	s.statues[7] = "anchor_statue"
	var before: Dictionary = s.to_dict()
	var view := HarbourView.new()
	add_child_autofree(view)
	view.setup(s)
	await wait_frames(2)
	assert_eq(s.to_dict(), before)


func test_view_without_state_draws_nothing_and_does_not_crash() -> void:
	var view := HarbourView.new()
	add_child_autofree(view)
	await wait_frames(2)
	assert_null(view.state)


func test_building_labels_are_wide_enough_and_stay_on_screen_apart() -> void:
	var longest: String = "Lumber camp Lv 1 > 2"
	var width: float = ThemeDB.fallback_font.get_string_size(longest, HORIZONTAL_ALIGNMENT_LEFT, -1, 14).x
	assert_lt(width, HarbourLayout.LABEL_WIDTH)
	var rects: Array[Rect2] = []
	for plot: int in BuildingData.FIRST_DECOR_PLOT:
		var at: Vector2 = HarbourLayout.label_position(plot)
		var rect := Rect2(at - Vector2(0.0, 14.0), Vector2(HarbourLayout.LABEL_WIDTH, 18.0))
		assert_true(Rect2(Vector2.ZERO, HarbourLayout.SIZE).encloses(rect), "plot %d" % plot)
		for other: Rect2 in rects:
			assert_false(rect.intersects(other), "plot %d" % plot)
		rects.append(rect)


func test_scroll_height_is_the_content_up_to_the_room_left() -> void:
	assert_eq(HarbourLayout.scroll_height(100.0, 720.0, 150.0, 90.0), 100.0)
	assert_eq(HarbourLayout.scroll_height(900.0, 720.0, 150.0, 90.0), 720.0 - 16.0 - 150.0 - 90.0)
	assert_eq(HarbourLayout.scroll_height(900.0, 100.0, 150.0, 90.0), HarbourButton.MIN_HEIGHT)
