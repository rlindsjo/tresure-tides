extends GutTest


## State with one captain per entry; each entry is [gold, wood, fish].
func _state(banked: Array) -> VoyageState:
	var s := VoyageState.new()
	for i: int in banked.size():
		var c := Captain.new()
		c.id = i + 1
		c.slot = i
		c.banked_gold = banked[i][0]
		c.banked_wood = banked[i][1]
		c.banked_fish = banked[i][2]
		s.captains.append(c)
	return s


func _places(banked: Array) -> Array:
	var out: Array = []
	for row: Dictionary in VoyageResult.from_state(_state(banked)).rows:
		out.append(row["place"])
	return out


func _bonuses(banked: Array) -> Array:
	var out: Array = []
	for row: Dictionary in VoyageResult.from_state(_state(banked)).rows:
		out.append(row["bonus"])
	return out


func test_three_captains_get_places_values_and_bonuses() -> void:
	var r: VoyageResult = VoyageResult.from_state(_state([[10, 5, 5], [3, 4, 3], [2, 1, 1]]))
	assert_eq(r.rows.size(), 3)
	assert_eq(r.rows[0], {"captain_id": 1, "gold": 10, "wood": 5, "fish": 5, "value": 20,
		"place": 1, "bonus_percent": 50, "bonus": 10, "total": 30, "unbanked": 0})
	assert_eq(r.rows[1]["value"], 10)
	assert_eq(r.rows[1]["place"], 2)
	assert_eq(r.rows[1]["bonus"], 2)  # 25% of 10 = 2.5, rounded down
	assert_eq(r.rows[2]["place"], 3)
	assert_eq(r.rows[2]["bonus"], 0)  # 10% of 4 = 0.4, rounded down
	assert_eq(r.rows[2]["total"], 4)


func test_fourth_place_gets_no_bonus() -> void:
	assert_eq(_places([[10, 0, 0], [8, 0, 0], [6, 0, 0], [4, 0, 0]]), [1, 2, 3, 4])
	assert_eq(_bonuses([[10, 0, 0], [8, 0, 0], [6, 0, 0], [40, 0, 0]]), [2, 0, 0, 20])


func test_rows_follow_captain_id_order_not_ranking() -> void:
	var r: VoyageResult = VoyageResult.from_state(_state([[1, 0, 0], [9, 0, 0]]))
	assert_eq(r.rows[0]["captain_id"], 1)
	assert_eq(r.rows[0]["place"], 2)
	assert_eq(r.rows[1]["place"], 1)


func test_tie_for_first_shares_first_and_next_is_third() -> void:
	assert_eq(_places([[10, 0, 0], [10, 0, 0], [5, 0, 0]]), [1, 1, 3])
	assert_eq(_bonuses([[10, 0, 0], [10, 0, 0], [5, 0, 0]]), [5, 5, 0])


func test_tie_for_second_shares_second_and_next_is_fourth() -> void:
	assert_eq(_places([[20, 0, 0], [10, 0, 0], [10, 0, 0], [5, 0, 0]]), [1, 2, 2, 4])
	assert_eq(_bonuses([[20, 0, 0], [10, 0, 0], [10, 0, 0], [5, 0, 0]]), [10, 2, 2, 0])


func test_tie_for_third_both_get_third_bonus() -> void:
	assert_eq(_places([[20, 0, 0], [15, 0, 0], [10, 0, 0], [10, 0, 0]]), [1, 2, 3, 3])
	assert_eq(_bonuses([[20, 0, 0], [15, 0, 0], [10, 0, 0], [10, 0, 0]]), [10, 3, 1, 1])


func test_tie_for_last_below_third_gets_nothing() -> void:
	assert_eq(_places([[30, 0, 0], [20, 0, 0], [10, 0, 0], [5, 0, 0], [5, 0, 0]]), [1, 2, 3, 4, 4])


func test_all_equal_all_first_with_full_bonus() -> void:
	assert_eq(_places([[8, 0, 0], [0, 8, 0], [0, 0, 8], [4, 2, 2]]), [1, 1, 1, 1])
	assert_eq(_bonuses([[8, 0, 0], [0, 8, 0], [0, 0, 8], [4, 2, 2]]), [4, 4, 4, 4])


func test_all_zero_all_first_with_zero_bonus() -> void:
	var r: VoyageResult = VoyageResult.from_state(_state([[0, 0, 0], [0, 0, 0]]))
	for row: Dictionary in r.rows:
		assert_eq(row["place"], 1)
		assert_eq(row["bonus"], 0)
		assert_eq(row["total"], 0)


func test_bonus_rounds_down() -> void:
	assert_eq(_bonuses([[1, 0, 0]]), [0])  # 0.5
	assert_eq(_bonuses([[3, 0, 0]]), [1])  # 1.5
	assert_eq(_bonuses([[29, 0, 0], [19, 0, 0], [17, 0, 0]]), [14, 4, 1])  # 14.5, 4.75, 1.7
	assert_eq(_bonuses([[0, 5, 0], [0, 0, 0], [0, 0, 29]]), [1, 0, 14])  # 29 wins: 14.5


func test_unbanked_cargo_and_purse_are_counted_but_not_valued() -> void:
	var s: VoyageState = _state([[2, 1, 1]])
	var ship := Ship.new()
	ship.captain_id = 1
	ship.cargo = ["wood", "fish"] as Array[String]
	ship.purse = 99
	s.ships.append(ship)
	var row: Dictionary = VoyageResult.from_state(s).rows[0]
	assert_eq(row["value"], 4)
	assert_eq(row["total"], 6)
	assert_eq(row["unbanked"], 3)  # two cargo slots and the purse as one item


func test_unbanked_sums_ships_of_that_captain_only() -> void:
	var s: VoyageState = _state([[0, 0, 0], [0, 0, 0]])
	for cid: int in [1, 1, 2]:
		var ship := Ship.new()
		ship.captain_id = cid
		ship.cargo = ["wood"] as Array[String]
		s.ships.append(ship)
	s.ships[2].purse = 0
	var r: VoyageResult = VoyageResult.from_state(s)
	assert_eq(r.rows[0]["unbanked"], 2)
	assert_eq(r.rows[1]["unbanked"], 1)


func test_bonus_percent_follows_the_place() -> void:
	var r: VoyageResult = VoyageResult.from_state(
		_state([[20, 0, 0], [15, 0, 0], [10, 0, 0], [5, 0, 0]]))
	var pcts: Array = []
	for row: Dictionary in r.rows:
		pcts.append(row["bonus_percent"])
	assert_eq(pcts, [50, 25, 10, 0])


func test_four_captains_tie_for_first_and_third() -> void:
	# Values 10, 10, 5, 5: places 1, 1, 3, 3. Place 3 is paid 10%, which rounds to 0.
	var b: Array = [[10, 0, 0], [10, 0, 0], [5, 0, 0], [5, 0, 0]]
	assert_eq(_places(b), [1, 1, 3, 3])
	assert_eq(_bonuses(b), [5, 5, 0, 0])
	assert_eq(VoyageResult.from_state(_state(b)).rows[2]["bonus_percent"], 10)
	assert_eq(VoyageResult.from_state(_state(b)).rows[3]["bonus_percent"], 10)


func test_three_captains_tied_for_second_nobody_gets_ten_percent() -> void:
	var r: VoyageResult = VoyageResult.from_state(_state([[9, 0, 0], [5, 0, 0], [5, 0, 0]]))
	assert_eq(_places([[9, 0, 0], [5, 0, 0], [5, 0, 0]]), [1, 2, 2])
	for row: Dictionary in r.rows:
		assert_ne(row["bonus_percent"], 10)
	assert_eq(r.rows[2]["bonus_percent"], 25)


func test_four_captains_distinct_pay_three_and_not_the_fourth() -> void:
	var r: VoyageResult = VoyageResult.from_state(
		_state([[40, 0, 0], [30, 0, 0], [20, 0, 0], [10, 0, 0]]))
	assert_eq([r.rows[0]["bonus"], r.rows[1]["bonus"], r.rows[2]["bonus"], r.rows[3]["bonus"]],
		[20, 7, 2, 0])


func test_three_captains_distinct_all_paid() -> void:
	var r: VoyageResult = VoyageResult.from_state(_state([[40, 0, 0], [30, 0, 0], [20, 0, 0]]))
	assert_eq([r.rows[0]["bonus_percent"], r.rows[1]["bonus_percent"],
		r.rows[2]["bonus_percent"]], [50, 25, 10])


func test_rounding_examples() -> void:
	assert_eq(_bonuses([[7, 0, 0]]), [3])
	assert_eq(_bonuses([[9, 0, 0], [9, 0, 0], [3, 0, 0]]), [4, 4, 0])


func test_all_tied_three_captains_all_first_with_full_bonus() -> void:
	var b: Array = [[6, 0, 0], [0, 6, 0], [0, 0, 6]]
	assert_eq(_places(b), [1, 1, 1])
	assert_eq(_bonuses(b), [3, 3, 3])


func test_row_for_finds_by_captain_id() -> void:
	var r: VoyageResult = VoyageResult.from_state(_state([[1, 0, 0], [2, 0, 0]]))
	assert_eq(r.row_for(2)["value"], 2)
	assert_true(r.row_for(9).is_empty())


func test_no_captains_gives_no_rows() -> void:
	assert_eq(VoyageResult.from_state(VoyageState.new()).rows.size(), 0)


func test_dict_round_trip_through_json() -> void:
	var r: VoyageResult = VoyageResult.from_state(_state([[3, 2, 1], [3, 2, 1], [1, 0, 0]]))
	var parsed: Variant = JSON.parse_string(JSON.stringify(r.to_dict(), "", true, true))
	var back: VoyageResult = VoyageResult.from_dict(parsed)
	assert_not_null(back)
	assert_eq(StateHash.of(back.to_dict()), StateHash.of(r.to_dict()))
	assert_false(StateHash.has_unsupported(r.to_dict()))


func test_from_dict_rejects_malformed_input() -> void:
	var good: Dictionary = VoyageResult.from_state(_state([[3, 0, 0], [1, 0, 0]])).to_dict()
	assert_null(VoyageResult.from_dict({}))
	assert_null(VoyageResult.from_dict({"rows": "x"}))
	assert_null(VoyageResult.from_dict({"rows": [5]}))
	var missing: Dictionary = good.duplicate(true)
	missing["rows"][0].erase("bonus")
	assert_null(VoyageResult.from_dict(missing))
	var wrong_type: Dictionary = good.duplicate(true)
	wrong_type["rows"][0]["gold"] = "3"
	assert_null(VoyageResult.from_dict(wrong_type))
	var inconsistent: Dictionary = good.duplicate(true)
	inconsistent["rows"][0]["place"] = 2
	assert_null(VoyageResult.from_dict(inconsistent))
	var dup_ids: Dictionary = good.duplicate(true)
	dup_ids["rows"][1]["captain_id"] = 1
	assert_null(VoyageResult.from_dict(dup_ids))
	var unsorted: Dictionary = good.duplicate(true)
	unsorted["rows"].reverse()
	assert_null(VoyageResult.from_dict(unsorted))
	var bad_value: Dictionary = good.duplicate(true)
	bad_value["rows"][0]["value"] = 4
	assert_null(VoyageResult.from_dict(bad_value))
	var bad_total: Dictionary = good.duplicate(true)
	bad_total["rows"][0]["total"] += 1
	assert_null(VoyageResult.from_dict(bad_total))
	var negative: Dictionary = good.duplicate(true)
	negative["rows"][0]["bonus"] = -1
	negative["rows"][0]["total"] = 2
	assert_null(VoyageResult.from_dict(negative))


func test_from_dict_rejects_a_bonus_that_does_not_match_the_percent() -> void:
	var d: Dictionary = VoyageResult.from_state(_state([[10, 0, 0], [4, 0, 0]])).to_dict()
	d["rows"][0]["bonus"] = 7  # 70% of 10
	d["rows"][0]["total"] = 17
	assert_null(VoyageResult.from_dict(d))


func test_from_dict_rejects_a_percent_that_does_not_match_the_place() -> void:
	var d: Dictionary = VoyageResult.from_state(_state([[10, 0, 0], [4, 0, 0]])).to_dict()
	d["rows"][1]["bonus_percent"] = 50  # place 2 is paid 25%
	d["rows"][1]["bonus"] = 2
	d["rows"][1]["total"] = 6
	assert_null(VoyageResult.from_dict(d))
	var odd: Dictionary = VoyageResult.from_state(_state([[10, 0, 0], [4, 0, 0]])).to_dict()
	odd["rows"][1]["bonus_percent"] = 30
	assert_null(VoyageResult.from_dict(odd))


func test_from_dict_rejects_negative_or_missing_unbanked() -> void:
	var d: Dictionary = VoyageResult.from_state(_state([[10, 0, 0]])).to_dict()
	var neg: Dictionary = d.duplicate(true)
	neg["rows"][0]["unbanked"] = -1
	assert_null(VoyageResult.from_dict(neg))
	var gone: Dictionary = d.duplicate(true)
	gone["rows"][0].erase("unbanked")
	assert_null(VoyageResult.from_dict(gone))
