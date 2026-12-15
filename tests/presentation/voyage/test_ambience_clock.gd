extends GutTest
## AmbienceClock: a 20 Hz tick counted from frame deltas.


func test_starts_at_zero() -> void:
	var clock := AmbienceClock.new()
	assert_eq(clock.tick, 0)
	assert_eq(clock.time(), 0.0)


func test_same_total_time_gives_same_tick_whatever_the_frame_rate() -> void:
	var fast := AmbienceClock.new()
	var slow := AmbienceClock.new()
	for i in 100:
		fast.advance(0.01)
	for i in 4:
		slow.advance(0.25)
	assert_eq(fast.tick, 20)
	assert_eq(slow.tick, fast.tick)


func test_alpha_is_the_fraction_of_the_next_tick() -> void:
	var clock := AmbienceClock.new()
	clock.advance(0.075)
	assert_eq(clock.tick, 1)
	assert_almost_eq(clock.alpha(), 0.5, 0.0001)


func test_negative_delta_does_not_run_backwards() -> void:
	var clock := AmbienceClock.new()
	clock.advance(0.1)
	clock.advance(-1.0)
	assert_eq(clock.tick, 2)
