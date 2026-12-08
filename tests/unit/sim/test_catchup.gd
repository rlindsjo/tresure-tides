extends GutTest
## Leader and trailing flags (spec M4 T3). Banked value only, ties share a place.

const SLOOP: int = ShipClass.Kind.SLOOP


## `values` are the banked gold of captains 1..n (one captain per dock).
func _voyage(values: Array[int]) -> Voyage:
	var docks: Array[Vector2i] = []
	var classes: Array[int] = []
	for i: int in values.size():
		docks.append(Vector2i(i * 5, 0))
		classes.append(SLOOP)
	var v: Voyage = SimHelpers.quiet(SimHelpers.voyage(SimHelpers.empty_sea(30, 3), docks, classes))
	_bank(v, values)
	return v


func _bank(v: Voyage, values: Array[int]) -> void:
	for i: int in values.size():
		v.get_state().get_captain(i + 1).banked_gold = values[i]


func _lists(v: Voyage) -> Array:
	var r: Dictionary = CatchUp.compute(v.get_state())
	return [r["leaders"], r["trailing"]]


func test_all_tied_at_zero_flags_nobody() -> void:
	assert_eq(_lists(_voyage([0, 0, 0] as Array[int])), [[], []])


func test_all_tied_above_zero_flags_nobody() -> void:
	assert_eq(_lists(_voyage([9, 9, 9, 9] as Array[int])), [[], []])


func test_leader_and_trailing_with_three_captains() -> void:
	assert_eq(_lists(_voyage([20, 8, 12] as Array[int])), [[1], [2]])


func test_ties_at_the_top_and_bottom_flag_everyone_tied() -> void:
	assert_eq(_lists(_voyage([20, 20, 8, 8] as Array[int])), [[1, 2], [3, 4]])


func test_gap_exactly_the_minimum_trails_and_one_less_does_not() -> void:
	var gap: int = SimConstants.CATCHUP_MIN_GAP
	assert_eq(_lists(_voyage([gap, 0, gap] as Array[int])), [[1, 3], [2]])
	assert_eq(_lists(_voyage([gap - 1, 0, gap - 1] as Array[int])), [[1, 3], []])


func test_small_leader_with_nobody_trailing_is_still_flagged() -> void:
	assert_eq(_lists(_voyage([1, 0, 0] as Array[int])), [[1], []])


func test_only_the_lowest_value_trails() -> void:
	assert_eq(_lists(_voyage([30, 10, 2, 2] as Array[int])), [[1], [3, 4]])


func test_value_is_gold_plus_wood_plus_fish_and_cargo_is_ignored() -> void:
	var v: Voyage = _voyage([0, 0, 0] as Array[int])
	var s: VoyageState = v.get_state()
	s.get_captain(1).banked_wood = 4
	s.get_captain(1).banked_fish = 3
	s.first_ship_of(2).cargo.append("wood")
	s.first_ship_of(2).purse = 50
	assert_eq(_lists(v), [[1], [2, 3]])


func test_update_stores_the_lists_and_emits_once_per_change() -> void:
	var v: Voyage = _voyage([20, 0, 10] as Array[int])
	var s: VoyageState = v.get_state()
	var events: Array[GameEvent] = []
	CatchUp.update(s, events)
	CatchUp.update(s, events)
	assert_eq(s.leaders, [1] as Array[int])
	assert_eq(s.trailing, [2] as Array[int])
	assert_eq(events.size(), 1)
	assert_eq(events[0].type, CatchUp.EVENT_CATCHUP_CHANGED)
	assert_eq(events[0].data["leaders"], [1])
	assert_eq(events[0].data["trailing"], [2])


func test_a_rank_change_swaps_the_lists_and_fires_once() -> void:
	var v: Voyage = _voyage([20, 0, 10] as Array[int])
	var s: VoyageState = v.get_state()
	var events: Array[GameEvent] = []
	CatchUp.update(s, events)
	events.clear()
	s.get_captain(2).banked_gold = 30  # captain 2 banks and overtakes
	CatchUp.update(s, events)
	CatchUp.update(s, events)
	assert_eq(events.size(), 1)
	assert_eq(s.leaders, [2] as Array[int])
	assert_eq(s.trailing, [3] as Array[int])


func test_lists_clear_when_the_race_evens_out() -> void:
	var v: Voyage = _voyage([20, 0, 10] as Array[int])
	var s: VoyageState = v.get_state()
	var events: Array[GameEvent] = []
	CatchUp.update(s, events)
	s.get_captain(2).banked_gold = 20
	s.get_captain(3).banked_gold = 20
	CatchUp.update(s, events)
	assert_eq(s.leaders, [] as Array[int])
	assert_eq(s.trailing, [] as Array[int])
	assert_eq(events.size(), 2)


func test_the_voyage_step_runs_the_ranking_after_banking() -> void:
	var v: Voyage = _voyage([20, 0, 10] as Array[int])
	v.step()
	assert_eq(v.get_state().leaders, [1] as Array[int])
	assert_eq(SimHelpers.of_type(v.drain_events(), CatchUp.EVENT_CATCHUP_CHANGED).size(), 1)
