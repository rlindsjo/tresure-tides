extends GutTest

const T0: int = 1000


func _add(s: HarbourState, id: String, plot: int, level: int) -> HarbourBuilding:
	var b := HarbourBuilding.new()
	b.id = id
	b.plot = plot
	b.level = level
	s.buildings[id] = b
	return b


func test_decor_plot_and_bad_plot() -> void:
	var s: HarbourState = HarbourState.new_game()
	assert_eq(HarbourPanelState.for_plot(s, 7, T0)["kind"], HarbourPanelState.KIND_DECOR)
	assert_true(HarbourPanelState.for_plot(s, 9, T0).is_empty())
	assert_true(HarbourPanelState.for_plot(s, -1, T0).is_empty())


func test_empty_plot_lists_every_unbuilt_building_with_cost_and_time() -> void:
	var s: HarbourState = HarbourState.new_game()
	var info: Dictionary = HarbourPanelState.for_plot(s, 1, T0)
	assert_eq(info["kind"], HarbourPanelState.KIND_EMPTY)
	var ids: Array = []
	for o: Dictionary in info["options"]:
		ids.append(o["id"])
	assert_eq(ids.size(), 6, "all but the dock")
	assert_false(ids.has(BuildingData.DOCK))
	for o: Dictionary in info["options"]:
		if o["id"] == BuildingData.SHIPYARD:
			assert_eq(o["cost_text"], "15 gold, 12 wood")
			assert_eq(o["time_text"], "30 s")
			assert_false(o["affordable"], "new game has 10 wood")
		if o["id"] == BuildingData.TAVERN:
			assert_eq(o["cost_text"], "17 gold, 12 wood, 4 fish")
			assert_false(o["affordable"], "no fish")


func test_built_options_disappear() -> void:
	var s: HarbourState = HarbourState.new_game()
	_add(s, BuildingData.TAVERN, 2, 1)
	assert_eq(HarbourPanelState.for_plot(s, 1, T0)["options"].size(), 5)


func test_idle_building_offers_next_level() -> void:
	var s: HarbourState = HarbourState.new_game()
	var info: Dictionary = HarbourPanelState.for_plot(s, 0, T0)
	assert_eq(info["kind"], HarbourPanelState.KIND_BUILDING)
	assert_eq(info["status"], HarbourPanelState.STATUS_IDLE)
	assert_eq(info["next"]["level"], 2)
	assert_eq(info["next"]["cost_text"], "20 gold, 8 wood")
	assert_eq(info["next"]["time_text"], "1 min")
	assert_true(info["next"]["affordable"])
	assert_eq(info["title"], "Dock Lv 1")


func test_unaffordable_upgrade_is_flagged() -> void:
	var s: HarbourState = HarbourState.new_game()
	s.gold = 19
	assert_false(HarbourPanelState.for_plot(s, 0, T0)["next"]["affordable"])


func test_max_level_has_no_next() -> void:
	var s: HarbourState = HarbourState.new_game()
	s.buildings[BuildingData.DOCK].level = 3
	var info: Dictionary = HarbourPanelState.for_plot(s, 0, T0)
	assert_eq(info["status"], HarbourPanelState.STATUS_MAX)
	assert_true(info["next"].is_empty())


func test_busy_building_shows_progress_and_time_left() -> void:
	var s: HarbourState = HarbourState.new_game()
	var d: HarbourBuilding = s.buildings[BuildingData.DOCK]
	d.upgrade_to = 2
	d.ready_at = T0 + 45  # a 60 s build with 45 s left
	var info: Dictionary = HarbourPanelState.for_plot(s, 0, T0)
	assert_eq(info["status"], HarbourPanelState.STATUS_BUSY)
	assert_almost_eq(info["progress"] as float, 0.25, 0.001)
	assert_eq(info["remaining"], 45)
	assert_eq(info["remaining_text"], "45 s")
	assert_eq(info["title"], "Dock Lv 1 > 2")
	assert_eq(info["next"]["level"], 2)


func test_progress_clamps_when_overdue_and_clock_behind_uses_last_seen() -> void:
	var s: HarbourState = HarbourState.new_game()
	var d: HarbourBuilding = s.buildings[BuildingData.DOCK]
	d.upgrade_to = 2
	d.ready_at = T0 + 45
	assert_eq(HarbourPanelState.for_plot(s, 0, T0 + 500)["progress"], 1.0)
	assert_eq(HarbourPanelState.for_plot(s, 0, T0 + 500)["remaining"], 0)
	s.last_seen = T0 + 30
	assert_eq(HarbourPanelState.for_plot(s, 0, 0)["remaining"], 15)


func test_first_construction_shows_under_construction() -> void:
	var s: HarbourState = HarbourState.new_game()
	var b: HarbourBuilding = _add(s, BuildingData.SHIPYARD, 1, 0)
	b.upgrade_to = 1
	b.ready_at = T0 + 15
	var info: Dictionary = HarbourPanelState.for_plot(s, 1, T0)
	assert_eq(info["effect"], "Under construction")
	assert_almost_eq(info["progress"] as float, 0.5, 0.001)
	assert_false(info["collect"]["available"])


func test_collect_info_projects_without_changing_the_building() -> void:
	var s: HarbourState = HarbourState.new_game()
	var b: HarbourBuilding = _add(s, BuildingData.LUMBER_CAMP, 2, 1)
	b.since = T0
	var c: Dictionary = HarbourPanelState.for_plot(s, 2, T0 + 450)["collect"]
	assert_true(c["available"])
	assert_eq(c["stored"], 3)
	assert_eq(c["resource"], "wood")
	assert_eq(c["label"], "Collect 3 wood")
	assert_eq(b.stored, 0)
	assert_eq(b.since, T0)


func test_collect_info_nothing_yet_and_non_producer() -> void:
	var s: HarbourState = HarbourState.new_game()
	var b: HarbourBuilding = _add(s, BuildingData.FISHERY, 2, 1)
	b.since = T0
	assert_false(HarbourPanelState.for_plot(s, 2, T0 + 10)["collect"]["available"])
	assert_eq(HarbourPanelState.for_plot(s, 0, T0)["collect"]["resource"], "")


func test_collect_info_capped_at_storage() -> void:
	var s: HarbourState = HarbourState.new_game()
	var b: HarbourBuilding = _add(s, BuildingData.LUMBER_CAMP, 2, 1)
	b.since = T0
	var c: Dictionary = HarbourPanelState.for_plot(s, 2, T0 + 100000)["collect"]
	assert_eq(c["stored"], c["cap"])


func test_panel_cost_is_what_build_takes() -> void:
	var s: HarbourState = HarbourState.new_game()
	var opt: Dictionary = {}
	for o: Dictionary in HarbourPanelState.for_plot(s, 1, T0)["options"]:
		if o["id"] == BuildingData.LUMBER_CAMP:
			opt = o
	var before: Array[int] = [s.gold, s.wood, s.fish]
	assert_eq(HarbourRules.build(s, BuildCommand.make(BuildingData.LUMBER_CAMP, 1, T0)), HarbourRules.OK)
	assert_eq(before[0] - s.gold, opt["cost"][0])
	assert_eq(before[1] - s.wood, opt["cost"][1])
	assert_eq(before[2] - s.fish, opt["cost"][2])


func test_every_building_level_has_effect_text() -> void:
	for id: String in BuildingData.IDS:
		for level: int in range(1, BuildingData.max_level(id) + 1):
			assert_ne(HarbourPanelState.effect_text(id, level), "", "%s %d" % [id, level])


func test_duration_text() -> void:
	assert_eq(HarbourPanelState.duration_text(0), "instant")
	assert_eq(HarbourPanelState.duration_text(59), "59 s")
	assert_eq(HarbourPanelState.duration_text(120), "2 min")
	assert_eq(HarbourPanelState.duration_text(150), "2 min 30 s")
	assert_eq(HarbourPanelState.duration_text(3600), "1 h")
	assert_eq(HarbourPanelState.duration_text(3900), "1 h 5 min")


func test_cost_text_and_error_text() -> void:
	assert_eq(HarbourPanelState.cost_text([0, 0, 0] as Array[int]), "Free")
	assert_eq(HarbourPanelState.cost_text([5, 0, 2] as Array[int]), "5 gold, 2 fish")
	assert_eq(HarbourPanelState.error_text(HarbourRules.NOT_ENOUGH_RESOURCES), "Not enough resources")
	assert_string_contains(HarbourPanelState.error_text("weird"), "weird")
