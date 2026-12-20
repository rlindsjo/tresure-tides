extends GutTest


func _result(values: Array[int]) -> VoyageResult:
	var r := VoyageResult.new()
	for i: int in values.size():
		r.rows.append(VoyageResult._make_row(i, values[i], 0, 0))
	r._assign_places()
	return r


func test_the_sole_first_place_player_won() -> void:
	assert_true(VictoryRule.player_won(_result([10, 5]), 0))


func test_a_player_in_second_place_did_not_win() -> void:
	assert_false(VictoryRule.player_won(_result([10, 5]), 1))


func test_a_shared_first_place_is_not_a_win() -> void:
	assert_false(VictoryRule.player_won(_result([10, 10, 5]), 0))


func test_an_unknown_player_did_not_win() -> void:
	assert_false(VictoryRule.player_won(_result([10, 5]), 7))


func test_a_win_plans_the_jingle_then_arrr_half_a_second_later() -> void:
	assert_eq(VictoryRule.victory_plan(_result([10, 5]), 0), [
		{"cue": AudioCue.VICTORY_JINGLE, "delay": 0.0},
		{"cue": AudioCue.ARRR, "delay": 0.5}] as Array[Dictionary])


func test_a_loss_or_tie_plans_nothing() -> void:
	assert_true(VictoryRule.victory_plan(_result([5, 10]), 0).is_empty())
	assert_true(VictoryRule.victory_plan(_result([10, 10]), 0).is_empty())
