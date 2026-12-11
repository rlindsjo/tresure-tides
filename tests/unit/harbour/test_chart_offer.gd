extends GutTest
## ChartOffer (docs/specs/m5.md "Charts").


func test_two_charts_without_a_map_maker() -> void:
	assert_eq(ChartOffer.offers(11, 0, 0).size(), 2)


func test_three_charts_with_a_map_maker_at_either_level() -> void:
	assert_eq(ChartOffer.offers(11, 0, 1).size(), 3)
	assert_eq(ChartOffer.offers(11, 0, 2).size(), 3)


func test_each_chart_has_seeds_mode_and_captains() -> void:
	for chart: Dictionary in ChartOffer.offers(5, 3, 2):
		assert_eq(chart.keys().size(), 4)
		assert_true(chart["map_seed"] is int and chart["map_seed"] >= 0)
		assert_true(chart["sim_seed"] is int and chart["sim_seed"] >= 0)
		assert_true(VoyageMode.is_valid(chart["mode"]))
		assert_true(chart["captains"] in [3, 4])


func test_offered_modes_differ() -> void:
	for counter: int in 20:
		for level: int in [0, 2]:
			var modes: Array = []
			for chart: Dictionary in ChartOffer.offers(77, counter, level):
				assert_false(modes.has(chart["mode"]), "counter %d repeats a mode" % counter)
				modes.append(chart["mode"])


func test_three_charts_offer_every_mode() -> void:
	var modes: Array = []
	for chart: Dictionary in ChartOffer.offers(3, 9, 1):
		modes.append(chart["mode"])
	modes.sort()
	assert_eq(modes, [VoyageMode.SPRINT, VoyageMode.STANDARD, VoyageMode.LONG_HAUL])


func test_same_inputs_give_the_same_charts() -> void:
	assert_eq(ChartOffer.offers(1234, 5, 1), ChartOffer.offers(1234, 5, 1))


func test_the_map_maker_adds_a_third_chart_after_the_same_two() -> void:
	var two: Array[Dictionary] = ChartOffer.offers(1234, 5, 0)
	var three: Array[Dictionary] = ChartOffer.offers(1234, 5, 1)
	assert_eq(three.slice(0, 2), two)


func test_the_counter_changes_the_charts() -> void:
	assert_ne(ChartOffer.offers(1234, 5, 1), ChartOffer.offers(1234, 6, 1))


func test_the_generator_seed_is_chart_seed_plus_counter_times_7919() -> void:
	assert_eq(ChartOffer.offers(1234, 1, 1), ChartOffer.offers(1234 + 7919, 0, 1))
	assert_eq(ChartOffer.offers(10, 3, 0), ChartOffer.offers(10 + 3 * 7919, 0, 0))


func test_the_seed_changes_the_charts() -> void:
	assert_ne(ChartOffer.offers(1234, 5, 1), ChartOffer.offers(1235, 5, 1))


func test_both_captain_counts_occur() -> void:
	var seen: Dictionary = {}
	for counter: int in 30:
		for chart: Dictionary in ChartOffer.offers(42, counter, 1):
			seen[chart["captains"]] = true
	assert_eq(seen.keys().size(), 2)
