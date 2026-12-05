extends GutTest


func test_sail_to_round_trips() -> void:
	var c := SailToCommand.new()
	c.captain_id = 2
	c.tick = 40
	c.target = Vector2i(7, 9)
	var back: SailToCommand = Command.from_dict(c.to_dict()) as SailToCommand
	assert_not_null(back)
	assert_eq(back.captain_id, 2)
	assert_eq(back.tick, 40)
	assert_eq(back.target, Vector2i(7, 9))


func test_claim_round_trips() -> void:
	var c := ClaimCommand.new()
	c.captain_id = 1
	c.tick = 5
	c.island_id = 13
	var back: ClaimCommand = Command.from_dict(c.to_dict()) as ClaimCommand
	assert_not_null(back)
	assert_eq(back.captain_id, 1)
	assert_eq(back.tick, 5)
	assert_eq(back.island_id, 13)


func test_cancel_round_trips() -> void:
	var c := CancelCommand.new()
	c.captain_id = 3
	c.tick = 8
	var back: CancelCommand = Command.from_dict(c.to_dict()) as CancelCommand
	assert_not_null(back)
	assert_eq(back.captain_id, 3)
	assert_eq(back.tick, 8)


func test_every_type_dict_equals_after_round_trip() -> void:
	var s := SailToCommand.new()
	s.target = Vector2i(1, 2)
	var cl := ClaimCommand.new()
	cl.island_id = 4
	for c: Command in [s, cl, CancelCommand.new()]:
		assert_eq(Command.from_dict(c.to_dict()).to_dict(), c.to_dict())


func test_type_names_are_distinct() -> void:
	var names: Array = [SailToCommand.new().type(), ClaimCommand.new().type(), CancelCommand.new().type()]
	assert_eq(names, ["sail_to", "claim", "cancel"])


func test_vector_is_stored_as_two_element_array() -> void:
	var c := SailToCommand.new()
	c.target = Vector2i(3, 4)
	assert_eq(c.to_dict()["target"], [3, 4])


func test_dict_survives_json_round_trip() -> void:
	var c := SailToCommand.new()
	c.captain_id = 1
	c.tick = 12
	c.target = Vector2i(5, 6)
	var parsed: Dictionary = JSON.parse_string(JSON.stringify(c.to_dict()))
	var back: SailToCommand = Command.from_dict(parsed) as SailToCommand
	assert_eq(back.target, Vector2i(5, 6))
	assert_eq(back.tick, 12)


func test_unknown_type_returns_null() -> void:
	assert_null(Command.from_dict({"type": "teleport", "captain_id": 0, "tick": 0}))


func test_missing_type_returns_null() -> void:
	assert_null(Command.from_dict({}))
