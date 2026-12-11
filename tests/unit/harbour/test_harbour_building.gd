extends GutTest

const HOUR: int = 3600


func _producer(id: String, level: int, since: int, stored: int = 0) -> HarbourBuilding:
	var b := HarbourBuilding.new()
	b.id = id
	b.plot = 1
	b.level = level
	b.since = since
	b.stored = stored
	return b


func test_seconds_per_unit_and_caps_match_spec() -> void:
	assert_eq(BuildingData.SECONDS_PER_UNIT["lumber_camp"], [150, 100, 70])
	assert_eq(BuildingData.SECONDS_PER_UNIT["fishery"], [180, 120, 85])
	assert_eq(BuildingData.PRODUCTION_CAP_SECONDS, 8 * HOUR)
	assert_eq([BuildingData.storage_cap("lumber_camp", 1), BuildingData.storage_cap("lumber_camp", 3)],
		[192, 411])
	assert_eq([BuildingData.storage_cap("fishery", 1), BuildingData.storage_cap("fishery", 3)],
		[160, 338])


func test_offline_accrual_over_hours() -> void:
	var b := _producer("lumber_camp", 1, 0)
	b.settle(3 * HOUR)
	assert_eq([b.stored, b.since], [72, 3 * HOUR])
	var f := _producer("fishery", 2, 100)
	f.settle(100 + 5 * HOUR)
	assert_eq([f.stored, f.since], [150, 100 + 5 * HOUR])


func test_unit_completes_at_exact_second_not_before() -> void:
	var b := _producer("lumber_camp", 1, 1000)
	b.settle(1149)
	assert_eq([b.stored, b.since], [0, 1000])
	b.settle(1150)
	assert_eq([b.stored, b.since], [1, 1150])


func test_remainder_is_kept_across_settles() -> void:
	var b := _producer("lumber_camp", 1, 0)
	b.settle(1000)
	assert_eq([b.stored, b.since], [6, 900])
	b.settle(1050)
	assert_eq([b.stored, b.since], [7, 1050])


func test_exactly_eight_hours_fills_the_cap() -> void:
	var b := _producer("lumber_camp", 1, 0)
	b.settle(8 * HOUR)
	assert_eq([b.stored, b.since], [192, 8 * HOUR])


func test_exactly_eight_hours_with_a_remainder_loses_the_remainder() -> void:
	var b := _producer("lumber_camp", 3, 500)
	b.settle(500 + 8 * HOUR)
	# 28800 / 70 = 411 units, 30 s left over: lost because the cap was reached.
	assert_eq([b.stored, b.since], [411, 500 + 8 * HOUR])


func test_overflow_past_eight_hours_is_lost_and_since_jumps_to_t() -> void:
	var b := _producer("fishery", 1, 0)
	b.settle(30 * HOUR + 77)
	assert_eq([b.stored, b.since], [160, 30 * HOUR + 77])
	b.settle(30 * HOUR + 77 + 179)
	assert_eq(b.stored, 160)


func test_cap_reached_before_eight_hours_keeps_the_remainder() -> void:
	var b := _producer("lumber_camp", 1, 0, 190)
	b.settle(1000)
	assert_eq([b.stored, b.since], [192, 900])


func test_stored_above_cap_is_kept() -> void:
	var b := _producer("lumber_camp", 1, 0, 300)
	b.settle(HOUR)
	assert_eq([b.stored, b.since], [300, HOUR])


func test_settle_does_nothing_at_or_before_since() -> void:
	var b := _producer("lumber_camp", 1, 1000, 5)
	b.settle(1000)
	b.settle(500)
	assert_eq([b.stored, b.since], [5, 1000])


func test_settle_ignores_level_zero_and_non_producers() -> void:
	var b := _producer("fishery", 0, 0)
	b.settle(HOUR)
	assert_eq([b.stored, b.since], [0, 0])
	var d := _producer("dock", 2, 0)
	d.settle(HOUR)
	assert_eq([d.stored, d.since], [0, 0])


func test_complete_settles_with_old_level_then_upgrades() -> void:
	var b := _producer("lumber_camp", 1, 0)
	b.upgrade_to = 2
	b.ready_at = 1000
	b.complete()
	assert_eq([b.level, b.stored, b.since], [2, 6, 900])


func test_complete_first_build_starts_production_at_ready_at() -> void:
	var b := _producer("fishery", 0, 0)
	b.upgrade_to = 1
	b.ready_at = 5000
	b.complete()
	assert_eq([b.level, b.stored, b.since], [1, 0, 5000])
