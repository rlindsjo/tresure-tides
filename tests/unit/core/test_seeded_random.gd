extends GutTest


func _sequence(r: SeededRandom, n: int) -> Array:
	var out: Array = []
	for i in n:
		out.append(r.randi_range(0, 1000000))
	return out


func test_same_seed_gives_same_sequence() -> void:
	assert_eq(_sequence(SeededRandom.new(42), 20), _sequence(SeededRandom.new(42), 20))


func test_different_seeds_give_different_sequences() -> void:
	assert_ne(_sequence(SeededRandom.new(1), 20), _sequence(SeededRandom.new(2), 20))


func test_reset_restarts_the_sequence() -> void:
	var r := SeededRandom.new(7)
	var first: Array = _sequence(r, 10)
	r.reset(7)
	assert_eq(_sequence(r, 10), first)


func test_state_snapshot_continues_exact_sequence() -> void:
	var r := SeededRandom.new(99)
	_sequence(r, 5)
	var state: int = r.get_state()
	var expected: Array = _sequence(r, 10)
	var other := SeededRandom.new(0)
	other.set_state(state)
	assert_eq(_sequence(other, 10), expected)


func test_randi_range_stays_inclusive_in_bounds() -> void:
	var r := SeededRandom.new(3)
	var seen_low := false
	var seen_high := false
	for i in 500:
		var v: int = r.randi_range(2, 4)
		assert_between(v, 2, 4)
		seen_low = seen_low or v == 2
		seen_high = seen_high or v == 4
	assert_true(seen_low and seen_high)


func test_randf_is_in_unit_interval() -> void:
	var r := SeededRandom.new(5)
	for i in 200:
		assert_between(r.randf(), 0.0, 1.0)


func test_randf_range_stays_in_bounds() -> void:
	var r := SeededRandom.new(5)
	for i in 200:
		assert_between(r.randf_range(-2.0, 3.0), -2.0, 3.0)


func test_chance_zero_never_and_one_always() -> void:
	var r := SeededRandom.new(8)
	for i in 100:
		assert_false(r.chance(0.0))
		assert_true(r.chance(1.0))


func test_chance_half_is_roughly_half() -> void:
	var r := SeededRandom.new(8)
	var hits: int = 0
	for i in 2000:
		if r.chance(0.5):
			hits += 1
	assert_between(hits, 850, 1150)


func test_pick_returns_an_element_of_the_array() -> void:
	var r := SeededRandom.new(11)
	var items: Array = ["a", "b", "c"]
	for i in 50:
		assert_has(items, r.pick(items))


func test_pick_on_empty_array_returns_null() -> void:
	assert_null(SeededRandom.new(1).pick([]))


func test_shuffle_keeps_the_same_elements() -> void:
	var items: Array = range(20)
	SeededRandom.new(4).shuffle(items)
	var sorted_items: Array = items.duplicate()
	sorted_items.sort()
	assert_eq(sorted_items, range(20))


func test_shuffle_is_deterministic_for_a_seed() -> void:
	var a: Array = range(20)
	var b: Array = range(20)
	SeededRandom.new(4).shuffle(a)
	SeededRandom.new(4).shuffle(b)
	assert_eq(a, b)


func test_shuffle_actually_reorders() -> void:
	var items: Array = range(20)
	SeededRandom.new(4).shuffle(items)
	assert_ne(items, range(20))


func test_shuffle_handles_empty_and_single_element() -> void:
	var empty: Array = []
	var one: Array = [1]
	var r := SeededRandom.new(4)
	r.shuffle(empty)
	r.shuffle(one)
	assert_eq(empty, [])
	assert_eq(one, [1])


func test_json_round_trip_continues_exact_sequence() -> void:
	var r := SeededRandom.new(123456789)
	_sequence(r, 7)
	var parsed: Dictionary = JSON.parse_string(JSON.stringify(r.to_dict(), "", true, true))
	var restored: SeededRandom = SeededRandom.from_dict(parsed)
	assert_eq(StateHash.of(restored.to_dict()), StateHash.of(r.to_dict()))
	assert_eq(_sequence(restored, 10), _sequence(r, 10))


func test_chance_draws_one_number_regardless_of_p() -> void:
	var a := SeededRandom.new(9)
	var b := SeededRandom.new(9)
	a.chance(1.0)
	a.chance(0.0)
	b.chance(0.3)
	b.chance(0.7)
	assert_eq(a.get_state(), b.get_state())


func test_from_dict_without_state_starts_fresh_from_seed() -> void:
	assert_eq(_sequence(SeededRandom.from_dict({"seed": "42"}), 10), _sequence(SeededRandom.new(42), 10))


func test_from_dict_accepts_number_values_without_crashing() -> void:
	var r: SeededRandom = SeededRandom.from_dict({"seed": 42})
	assert_eq(_sequence(r, 5), _sequence(SeededRandom.new(42), 5))


func test_from_dict_invalid_input_returns_null() -> void:
	assert_null(SeededRandom.from_dict({"seed": "abc"}))
	assert_null(SeededRandom.from_dict({"seed": "1", "state": "x"}))
	assert_null(SeededRandom.from_dict({"seed": [1]}))
	assert_null(SeededRandom.from_dict({"seed": 1.5}))
