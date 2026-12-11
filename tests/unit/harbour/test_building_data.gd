extends GutTest


func test_table_has_seven_buildings_with_spec_max_levels() -> void:
	var want: Dictionary = {"dock": 3, "shipyard": 3, "lumber_camp": 3, "fishery": 3,
		"lighthouse": 2, "map_maker": 2, "tavern": 3}
	assert_eq(BuildingData.IDS.size(), 7)
	for id: String in want:
		assert_true(BuildingData.exists(id), id)
		assert_eq(BuildingData.max_level(id), want[id], id)
	assert_false(BuildingData.exists("castle"))


func test_ids_are_sorted() -> void:
	var sorted: Array[String] = BuildingData.IDS.duplicate()
	sorted.sort()
	assert_eq(BuildingData.IDS, sorted)


func test_totals_after_start_dock_match_spec() -> void:
	var g: int = 0
	var w: int = 0
	var f: int = 0
	var levels: int = 0
	for id: String in BuildingData.IDS:
		for lv: int in range(1, BuildingData.max_level(id) + 1):
			var c: Array[int] = BuildingData.cost(id, lv)
			g += c[0]
			w += c[1]
			f += c[2]
			levels += 1
	assert_eq(levels, 19)
	assert_eq([g, w, f], [510, 327, 48])


func test_some_costs_and_times_match_spec_rows() -> void:
	assert_eq(_cost("dock", 3), [40, 20, 4])
	assert_eq(BuildingData.build_seconds("dock", 3), 180)
	assert_eq(_cost("fishery", 1), [10, 4, 0])
	assert_eq(BuildingData.build_seconds("fishery", 1), 0)
	assert_eq(_cost("tavern", 3), [54, 32, 16])
	assert_eq(BuildingData.build_seconds("shipyard", 3), 300)
	assert_eq(_cost("map_maker", 2), [42, 28, 8])


## Cost as a plain array, for comparing with literals.
func _cost(id: String, level: int) -> Array:
	var c: Array[int] = BuildingData.cost(id, level)
	return [c[0], c[1], c[2]]


func test_full_table_matches_every_spec_row() -> void:
	# [gold, wood, fish, build seconds] per target level, from docs/specs/m5.md.
	# Dock level 1 is the start building (not a spec cost row), so it starts at 2.
	var spec: Dictionary = {
		"dock": {2: [20, 8, 0, 60], 3: [40, 20, 4, 180]},
		"shipyard": {1: [15, 12, 0, 30], 2: [35, 25, 0, 120], 3: [55, 40, 0, 300]},
		"lumber_camp": {1: [10, 0, 0, 0], 2: [18, 12, 0, 120], 3: [33, 25, 0, 240]},
		"fishery": {1: [10, 4, 0, 0], 2: [18, 12, 0, 120], 3: [33, 25, 0, 240]},
		"lighthouse": {1: [17, 12, 0, 60], 2: [39, 25, 4, 180]},
		"map_maker": {1: [21, 15, 4, 90], 2: [42, 28, 8, 240]},
		"tavern": {1: [17, 12, 4, 60], 2: [33, 20, 8, 180], 3: [54, 32, 16, 300]},
	}
	var rows: int = 0
	for id: String in spec:
		for lv: int in spec[id]:
			var c: Array[int] = BuildingData.cost(id, lv)
			var got: Array = [c[0], c[1], c[2], BuildingData.build_seconds(id, lv)]
			assert_eq(got, spec[id][lv], "%s level %d" % [id, lv])
			rows += 1
	assert_eq(rows, 18, "19 levels minus the free start Dock level 1")


func test_build_times_are_within_zero_to_five_minutes() -> void:
	for id: String in BuildingData.IDS:
		for lv: int in range(1, BuildingData.max_level(id) + 1):
			var secs: int = BuildingData.build_seconds(id, lv)
			assert_between(secs, 0, 300, "%s %d" % [id, lv])


func test_plots_zero_to_six_build_seven_eight_decor() -> void:
	assert_eq(BuildingData.PLOT_COUNT, 9)
	for p: int in 7:
		assert_true(BuildingData.is_building_plot(p))
	assert_false(BuildingData.is_building_plot(7))
	assert_false(BuildingData.is_building_plot(8))
	assert_true(BuildingData.is_plot(8))
	assert_false(BuildingData.is_plot(9))
	assert_false(BuildingData.is_plot(-1))


func test_producers_are_lumber_camp_and_fishery() -> void:
	assert_true(BuildingData.is_producer("lumber_camp"))
	assert_true(BuildingData.is_producer("fishery"))
	assert_false(BuildingData.is_producer("dock"))
