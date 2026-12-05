extends GutTest


func test_new_validation_is_valid() -> void:
	assert_true(MapValidation.new().valid)


func test_validation_with_a_problem_is_invalid() -> void:
	var v := MapValidation.new()
	v.problems.append("something")
	assert_false(v.valid)


func test_new_validation_has_no_fairness_means() -> void:
	assert_true(MapValidation.new().fairness_means.is_empty())
