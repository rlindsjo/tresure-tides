extends GutTest


func test_seconds_per_mode() -> void:
	assert_eq(VoyageMode.seconds(VoyageMode.SPRINT), 300.0)
	assert_eq(VoyageMode.seconds(VoyageMode.STANDARD), 600.0)
	assert_eq(VoyageMode.seconds(VoyageMode.LONG_HAUL), 900.0)
	assert_eq(VoyageMode.seconds(7), 0.0)


func test_names() -> void:
	assert_eq(VoyageMode.name_of(VoyageMode.SPRINT), "Sprint")
	assert_eq(VoyageMode.name_of(VoyageMode.STANDARD), "Standard")
	assert_eq(VoyageMode.name_of(VoyageMode.LONG_HAUL), "Long haul")
	assert_eq(VoyageMode.name_of(-1), "")


func test_validity_and_all() -> void:
	assert_eq(VoyageMode.ALL.size(), 3)
	for mode: int in VoyageMode.ALL:
		assert_true(VoyageMode.is_valid(mode))
	assert_false(VoyageMode.is_valid(3))
	assert_false(VoyageMode.is_valid(-1))


func test_from_seconds_is_exact_or_minus_one() -> void:
	for mode: int in VoyageMode.ALL:
		assert_eq(VoyageMode.from_seconds(VoyageMode.seconds(mode)), mode)
	assert_eq(VoyageMode.from_seconds(301.0), -1)
	assert_eq(VoyageMode.from_seconds(0.0), -1)
	assert_eq(VoyageMode.from_seconds(60.0), -1)
