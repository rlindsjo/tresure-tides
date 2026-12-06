extends GutTest

## Values 10, 10, 5, 7: places 1, 1, 4, 3 (a tie shares place 1). Place 1 bonus
## is 50% of 10 = 5; the place 3 bonus is 10% of 7 = 0.7, rounded down to 0.
func _result() -> VoyageResult:
	var r := VoyageResult.new()
	var values: Array[int] = [10, 10, 5, 7]
	for i: int in values.size():
		r.rows.append(VoyageResult._make_row(i + 1, values[i], 0, 0))
	r._assign_places()
	return r


func _overlay(player_id: int) -> EndOverlay:
	var overlay := EndOverlay.new()
	add_child_autofree(overlay)
	overlay.setup(_result(), {1: 0, 2: 1, 3: 2, 4: 3}, player_id)
	return overlay


func test_rows_are_ordered_by_place_then_captain() -> void:
	var overlay: EndOverlay = _overlay(1)
	var places: Array[String] = []
	var names: Array[String] = []
	for cells: Array in overlay.row_cells:
		places.append(cells[0])
		names.append(cells[1])
	assert_eq(places, ["1", "1", "3", "4"] as Array[String])
	assert_eq(names, ["You (Red)", "Blue", "Yellow", "Green"] as Array[String])


func test_values_bonus_and_total_are_shown_with_ties_and_rounding_down() -> void:
	var overlay: EndOverlay = _overlay(1)
	assert_eq(overlay.row_cells[0].slice(2), ["10", "+5", "15"])
	assert_eq(overlay.row_cells[1].slice(2), ["10", "+5", "15"], "tied captain shares the bonus")
	assert_eq(overlay.row_cells[2].slice(2), ["7", "+0", "7"], "10% of 7 rounds down to 0")
	assert_eq(overlay.row_cells[3].slice(2), ["5", "+0", "5"])


func test_only_the_player_is_called_you() -> void:
	var overlay: EndOverlay = _overlay(3)
	var you: int = 0
	for cells: Array in overlay.row_cells:
		if str(cells[1]).begins_with("You"):
			you += 1
			assert_eq(cells[1], "You (Green)")
	assert_eq(you, 1)


func test_new_voyage_button_emits_the_signal() -> void:
	var overlay: EndOverlay = _overlay(1)
	watch_signals(overlay)
	overlay.new_voyage_button.pressed.emit()
	assert_signal_emitted(overlay, "new_voyage_requested")
