extends GutTest


func test_twenty_ticks_per_second() -> void:
	assert_eq(SimConstants.TICKS_PER_SECOND, 20)


func test_seconds_convert_to_ticks() -> void:
	assert_eq(SimConstants.seconds_to_ticks(3.0), 60)
	assert_eq(SimConstants.seconds_to_ticks(15.0), 300)


func test_fractional_seconds_round_to_nearest_tick() -> void:
	assert_eq(SimConstants.seconds_to_ticks(0.26), 5)
	assert_eq(SimConstants.seconds_to_ticks(0.0), 0)
