extends GutTest


func test_colour_bands() -> void:
	assert_eq(SafetyStyle.colour(100), SafetyStyle.GREEN)
	assert_eq(SafetyStyle.colour(61), SafetyStyle.GREEN)
	assert_eq(SafetyStyle.colour(60), SafetyStyle.AMBER)
	assert_eq(SafetyStyle.colour(30), SafetyStyle.AMBER)
	assert_eq(SafetyStyle.colour(29), SafetyStyle.RED)
	assert_eq(SafetyStyle.colour(0), SafetyStyle.RED)


func test_fraction_is_clamped() -> void:
	assert_eq(SafetyStyle.fraction(0), 0.0)
	assert_eq(SafetyStyle.fraction(50), 0.5)
	assert_eq(SafetyStyle.fraction(100), 1.0)
	assert_eq(SafetyStyle.fraction(150), 1.0)
	assert_eq(SafetyStyle.fraction(-5), 0.0)


func test_paint_bar_has_a_mark_at_each_quarter() -> void:
	assert_eq(PaintBar.step_marks(), [0.25, 0.5, 0.75] as Array[float])


func test_paint_bar_colour_changes_and_drenched_is_grey() -> void:
	assert_ne(PaintBar.fill_colour(0, false), PaintBar.fill_colour(100, false))
	assert_eq(PaintBar.fill_colour(100, true), PaintBar.fill_colour(0, true))
