extends GutTest


func test_two_numbers_are_a_cell() -> void:
	assert_true(CellCodec.is_cell([1, 2]))
	assert_true(CellCodec.is_cell([1.0, 2.0]))
	assert_eq(CellCodec.to_cell([3.0, 4.0]), Vector2i(3, 4))


func test_wrong_shapes_are_not_cells() -> void:
	assert_false(CellCodec.is_cell([1]))
	assert_false(CellCodec.is_cell([1, 2, 3]))
	assert_false(CellCodec.is_cell(["a", "b"]))
	assert_false(CellCodec.is_cell("12"))
	assert_false(CellCodec.is_cell(null))
	assert_false(CellCodec.is_cell({"x": 1}))
