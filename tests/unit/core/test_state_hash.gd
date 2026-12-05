extends GutTest


func test_hash_is_64_char_hex() -> void:
	var h: String = StateHash.of({"a": 1})
	assert_eq(h.length(), 64)
	assert_true(h.is_valid_hex_number())


func test_same_dict_gives_same_hash() -> void:
	assert_eq(StateHash.of({"a": 1, "b": [1, 2]}), StateHash.of({"a": 1, "b": [1, 2]}))


func test_key_order_does_not_change_hash() -> void:
	var a: Dictionary = {"x": 1, "y": {"p": 1, "q": 2}}
	var b: Dictionary = {"y": {"q": 2, "p": 1}, "x": 1}
	assert_eq(StateHash.of(a), StateHash.of(b))


func test_changed_nested_value_changes_hash() -> void:
	var a: Dictionary = {"x": {"y": [1, {"z": 5}]}}
	var b: Dictionary = {"x": {"y": [1, {"z": 6}]}}
	assert_ne(StateHash.of(a), StateHash.of(b))


func test_array_order_matters() -> void:
	assert_ne(StateHash.of({"a": [1, 2]}), StateHash.of({"a": [2, 1]}))


func test_int_and_float_are_distinct_but_consistent() -> void:
	assert_ne(StateHash.of({"a": 1}), StateHash.of({"a": 1.0}))
	assert_eq(StateHash.of({"a": 1.0}), StateHash.of({"a": 1.0}))
	assert_eq(StateHash.canonical(1), "1")
	assert_eq(StateHash.canonical(1.0), "1.000000000")


func test_floats_differing_below_nine_decimals_hash_alike() -> void:
	assert_eq(StateHash.of({"a": 0.1234567891}), StateHash.of({"a": 0.1234567894}))


func test_floats_differing_at_nine_decimals_hash_differently() -> void:
	assert_ne(StateHash.of({"a": 0.123456789}), StateHash.of({"a": 0.123456790}))


func test_negative_zero_hashes_like_zero() -> void:
	assert_eq(StateHash.of({"a": -0.0}), StateHash.of({"a": 0.0}))


func test_string_that_looks_like_number_differs_from_number() -> void:
	assert_ne(StateHash.of({"a": "1"}), StateHash.of({"a": 1}))


func test_vectors_hash_like_arrays() -> void:
	assert_eq(StateHash.of({"a": Vector2i(1, 2)}), StateHash.of({"a": [1, 2]}))


func test_packed_array_hashes_like_array() -> void:
	assert_eq(StateHash.of({"a": PackedByteArray([1, 0])}), StateHash.of({"a": [1, 0]}))


func test_bool_and_null_are_hashed() -> void:
	assert_ne(StateHash.of({"a": true}), StateHash.of({"a": false}))
	assert_ne(StateHash.of({"a": null}), StateHash.of({"a": false}))


func test_raw_json_differs_but_from_dict_round_trip_matches() -> void:
	var a := IdAllocator.new()
	a.allocate()
	var original: Dictionary = a.to_dict()
	var parsed: Dictionary = JSON.parse_string(JSON.stringify(original, "", true, true))
	assert_ne(StateHash.of(parsed), StateHash.of(original))
	assert_eq(StateHash.of(IdAllocator.from_dict(parsed).to_dict()), StateHash.of(original))


func test_unsupported_types_are_marked_not_crashed() -> void:
	assert_true(StateHash.canonical(Vector3(1, 2, 3)).begins_with(StateHash.UNSUPPORTED_PREFIX))
	assert_true(StateHash.canonical(Color.RED).begins_with(StateHash.UNSUPPORTED_PREFIX))
	assert_true(StateHash.canonical({"a": Vector3.ONE}).contains(StateHash.UNSUPPORTED_PREFIX))


func test_has_unsupported_detects_nested_unsupported_values() -> void:
	assert_true(StateHash.has_unsupported({"a": [Color.RED]}))
	assert_false(StateHash.has_unsupported({"a": [1, 2.5, "x", Vector2i(1, 1), null, true]}))
