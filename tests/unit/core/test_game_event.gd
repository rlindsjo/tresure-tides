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


func test_json_round_trip_keeps_type_and_tick() -> void:
	var e := GameEvent.make("voyage_ended", 777, {"gold": 5})
	var parsed: Dictionary = JSON.parse_string(JSON.stringify(e.to_dict(), "", true, true))
	var back: GameEvent = GameEvent.from_dict(parsed)
	assert_eq(back.type, "voyage_ended")
	assert_eq(back.tick, 777)
	assert_eq(back.data["gold"], 5)  # may be float 5.0; GUT compares numerically


func test_make_copies_its_data() -> void:
	var src: Dictionary = {"a": [1]}
	var e := GameEvent.make("x", 1, src)
	src["a"].append(2)
	assert_eq(e.data["a"], [1])


func test_malformed_event_returns_null() -> void:
	assert_null(GameEvent.from_dict({"type": "x", "tick": 1, "data": 5}))
	assert_null(GameEvent.from_dict({"type": 3, "tick": 1}))
	assert_null(GameEvent.from_dict({"type": "x", "tick": "later"}))
