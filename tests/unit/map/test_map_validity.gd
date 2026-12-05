extends GutTest
## Every seed from 1 to 1000 (alternating 3 and 4 captains) must give a valid map.

const SEED_COUNT: int = 1000


func test_seeds_1_to_1000_all_generate_valid_maps() -> void:
	var started: int = Time.get_ticks_msec()
	var total_attempts: int = 0
	var max_attempts: int = 0
	var invalid: int = 0
	for s: int in range(1, SEED_COUNT + 1):
		var captains: int = 3 if s % 2 == 1 else 4
		var report: GeneratedMap = MapGenerator.generate_with_report(s, captains)
		var v: MapValidation = MapValidator.validate(report.map)
		if not v.valid:
			invalid += 1
		assert_true(v.valid, "seed %d (%d captains): %s" % [s, captains, v.problems])
		total_attempts += report.attempts
		max_attempts = maxi(max_attempts, report.attempts)
	var elapsed: int = Time.get_ticks_msec() - started
	gut.p("map validity: %d seeds, mean attempts %.2f, max attempts %d, %d ms" % [
			SEED_COUNT, float(total_attempts) / SEED_COUNT, max_attempts, elapsed])
	assert_eq(invalid, 0)
	assert_lt(max_attempts, MapGenerator.MAX_ATTEMPTS)
