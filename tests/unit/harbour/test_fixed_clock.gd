extends GutTest


func test_fixed_clock_returns_set_time() -> void:
	var c := FixedClock.new(1000)
	assert_eq(c.now(), 1000)
	c.time = 5
	assert_eq(c.now(), 5)


func test_fixed_clock_moves_both_ways() -> void:
	var c := FixedClock.new(100)
	c.advance_by(50)
	assert_eq(c.now(), 150)
	c.advance_by(-70)
	assert_eq(c.now(), 80)


func test_fixed_clock_is_a_harbour_clock() -> void:
	var c: HarbourClock = FixedClock.new(7)
	assert_eq(c.now(), 7)
