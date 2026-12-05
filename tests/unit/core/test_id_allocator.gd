extends GutTest


func test_ids_are_increasing_and_unique() -> void:
	var a := IdAllocator.new()
	var first: int = a.allocate()
	var second: int = a.allocate()
	assert_gt(second, first)


func test_first_id_is_one() -> void:
	assert_eq(IdAllocator.new().allocate(), 1)


func test_round_trip_continues_the_numbering() -> void:
	var a := IdAllocator.new()
	a.allocate()
	a.allocate()
	var b: IdAllocator = IdAllocator.from_dict(a.to_dict())
	assert_eq(b.allocate(), a.allocate())


func test_from_empty_dict_starts_at_one() -> void:
	assert_eq(IdAllocator.from_dict({}).allocate(), 1)


func test_hundred_ids_strictly_increase_without_duplicates() -> void:
	var a := IdAllocator.new()
	var last: int = 0
	for i in 100:
		var id: int = a.allocate()
		assert_gt(id, last)
		last = id


func test_json_round_trip_keeps_state_hash() -> void:
	var a := IdAllocator.new()
	for i in 5:
		a.allocate()
	var parsed: Dictionary = JSON.parse_string(JSON.stringify(a.to_dict(), "", true, true))
	var b: IdAllocator = IdAllocator.from_dict(parsed)
	assert_eq(StateHash.of(b.to_dict()), StateHash.of(a.to_dict()))
	assert_eq(b.allocate(), a.allocate())
