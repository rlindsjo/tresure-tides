extends GutTest


func test_round_trip_keeps_all_fields() -> void:
	var e := GameEvent.make("island_claimed", 120, {"island_id": 3, "previous_owner": -1})
	var back: GameEvent = GameEvent.from_dict(e.to_dict())
	assert_eq(back.type, "island_claimed")
	assert_eq(back.tick, 120)
	assert_eq(back.data, {"island_id": 3, "previous_owner": -1})


func test_to_dict_copies_data() -> void:
	var e := GameEvent.make("x", 1, {"a": [1]})
	var d: Dictionary = e.to_dict()
	d["data"]["a"].append(2)
	assert_eq(e.data["a"], [1])


func test_from_empty_dict_gives_empty_event() -> void:
	var e: GameEvent = GameEvent.from_dict({})
	assert_eq(e.type, "")
	assert_eq(e.tick, 0)
	assert_eq(e.data, {})
