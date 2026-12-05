extends GutTest

const SLOOP: int = ShipClass.Kind.SLOOP


func _state(count: int) -> VoyageState:
	var docks: Array[Vector2i] = []
	var classes: Array[int] = []
	for i: int in count:
		docks.append(Vector2i(2 + i * 4, 2))
		classes.append(SLOOP)
	return SimHelpers.voyage(SimHelpers.empty_sea(30, 10), docks, classes).get_state()


func test_rows_are_sorted_by_place_then_slot() -> void:
	var state: VoyageState = _state(3)
	state.captain_for_slot(0).banked_gold = 3
	state.captain_for_slot(1).banked_gold = 9
	state.captain_for_slot(2).banked_wood = 5
	var rows: Array[Dictionary] = RankingRows.rows(state)
	assert_eq(rows.map(func(r: Dictionary) -> int: return r["slot"]), [1, 2, 0])
	assert_eq(rows.map(func(r: Dictionary) -> int: return r["place"]), [1, 2, 3])


func test_value_adds_gold_wood_and_fish() -> void:
	var state: VoyageState = _state(3)
	var c: Captain = state.captain_for_slot(0)
	c.banked_gold = 4
	c.banked_wood = 2
	c.banked_fish = 1
	assert_eq(RankingRows.rows(state)[0]["value"], 7)


func test_ties_share_the_better_place_and_sort_by_slot() -> void:
	var state: VoyageState = _state(3)
	state.captain_for_slot(0).banked_gold = 5
	state.captain_for_slot(1).banked_gold = 10
	state.captain_for_slot(2).banked_gold = 10
	var rows: Array[Dictionary] = RankingRows.rows(state)
	assert_eq(rows.map(func(r: Dictionary) -> int: return r["place"]), [1, 1, 3])
	assert_eq(rows.map(func(r: Dictionary) -> int: return r["slot"]), [1, 2, 0])


func test_everyone_at_zero_shares_first_place() -> void:
	for row: Dictionary in RankingRows.rows(_state(3)):
		assert_eq(row["place"], 1)


func test_rows_carry_the_slot_colour() -> void:
	var rows: Array[Dictionary] = RankingRows.rows(_state(3))
	for row: Dictionary in rows:
		assert_eq(row["color"], ViewConstants.slot_color(row["slot"]))
