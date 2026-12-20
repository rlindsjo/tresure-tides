extends GutTest

func test_gull_and_creak_delays_stay_within_their_intervals() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	for i: int in 200:
		assert_between(AmbienceSchedule.next_gull_delay(rng), 6.0, 20.0)
		assert_between(AmbienceSchedule.next_creak_delay(rng), 8.0, 25.0)


func test_pitches_stay_within_range() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 9
	for i: int in 200:
		assert_between(AmbienceSchedule.gull_pitch(rng), 0.85, 1.2)
		assert_between(AmbienceSchedule.creak_pitch(rng), 0.8, 1.2)


func test_same_seed_gives_same_delays() -> void:
	var a := RandomNumberGenerator.new()
	var b := RandomNumberGenerator.new()
	a.seed = 42
	b.seed = 42
	assert_eq(AmbienceSchedule.next_gull_delay(a), AmbienceSchedule.next_gull_delay(b))


func test_wind_volume_drifts_between_its_bounds_over_the_period() -> void:
	assert_almost_eq(AmbienceSchedule.wind_db(0.0), -22.0, 0.001)
	assert_almost_eq(AmbienceSchedule.wind_db(10.0), -14.0, 0.001)
	assert_almost_eq(AmbienceSchedule.wind_db(20.0), -22.0, 0.001)
	for i: int in 100:
		assert_between(AmbienceSchedule.wind_db(i * 0.7), -22.0, -14.0)
