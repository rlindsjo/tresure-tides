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
	var names: Array = [SailToCommand.new().type(), ClaimCommand.new().type(), CancelCommand.new().type(), BuyShipCommand.new().type()]
	assert_eq(names, ["sail_to", "claim", "cancel", "buy_ship"])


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


func _all_commands() -> Array[Command]:
	var s := SailToCommand.new()
	s.captain_id = 2
	s.tick = 33
	s.target = Vector2i(10, 20)
	var cl := ClaimCommand.new()
	cl.captain_id = 1
	cl.tick = 4
	cl.island_id = 6
	var ca := CancelCommand.new()
	ca.captain_id = 3
	ca.tick = 9
	return [s, cl, ca]


func test_json_round_trip_of_every_type_keeps_dict_and_hash() -> void:
	for c: Command in _all_commands():
		var parsed: Dictionary = JSON.parse_string(JSON.stringify(c.to_dict(), "", true, true))
		var back: Command = Command.from_dict(parsed)
		assert_not_null(back)
		assert_eq(back.captain_id, c.captain_id)
		assert_eq(back.to_dict(), c.to_dict())
		assert_eq(StateHash.of(back.to_dict()), StateHash.of(c.to_dict()))


func test_malformed_target_returns_null() -> void:
	var base: Dictionary = {"type": "sail_to", "captain_id": 0, "tick": 0}
	for bad: Variant in [null, 5, "x", [1], [1, 2, 3], ["a", "b"]]:
		var d: Dictionary = base.duplicate()
		d["target"] = bad
		assert_null(Command.from_dict(d), "target %s" % str(bad))
	assert_null(Command.from_dict(base))


func test_malformed_claim_and_header_fields_return_null() -> void:
	assert_null(Command.from_dict({"type": "claim", "island_id": "x"}))
	assert_null(Command.from_dict({"type": "claim"}))
	assert_null(Command.from_dict({"type": "cancel", "tick": "soon"}))
	assert_null(Command.from_dict({"type": "cancel", "captain_id": [1]}))


func test_ship_commands_round_trip_their_ship_id() -> void:
	var s := SailToCommand.new()
	s.captain_id = 2
	s.ship_id = 9
	s.target = Vector2i(1, 2)
	var cl := ClaimCommand.new()
	cl.ship_id = 10
	cl.island_id = 4
	var ca := CancelCommand.new()
	ca.ship_id = 11
	for c: ShipCommand in [s, cl, ca]:
		var d: Dictionary = c.to_dict()
		assert_eq(d["ship_id"], c.ship_id)
		var back: ShipCommand = Command.from_dict(JSON.parse_string(JSON.stringify(d))) as ShipCommand
		assert_not_null(back)
		assert_eq(back.ship_id, c.ship_id)
		assert_eq(back.to_dict(), d)


func test_ship_command_without_a_numeric_ship_id_is_rejected() -> void:
	for c: ShipCommand in [SailToCommand.new(), ClaimCommand.new(), CancelCommand.new(), BuyShipCommand.new()]:
		var d: Dictionary = c.to_dict()
		d.erase("ship_id")
		assert_null(Command.from_dict(d), "missing: " + c.type())
		d["ship_id"] = "3"
		assert_null(Command.from_dict(d), "string: " + c.type())
		d["ship_id"] = null
		assert_null(Command.from_dict(d), "null: " + c.type())


func test_sail_to_keeps_its_target_alongside_the_ship_id() -> void:
	var s := SailToCommand.new()
	s.ship_id = 7
	s.target = Vector2i(3, 4)
	var back := Command.from_dict(s.to_dict()) as SailToCommand
	assert_eq(back.target, Vector2i(3, 4))
	assert_eq(back.ship_id, 7)


func test_buy_ship_round_trips() -> void:
	var c := BuyShipCommand.new()
	c.captain_id = 2
	c.tick = 31
	c.ship_id = 8
	var d: Dictionary = c.to_dict()
	assert_eq(d, {"type": "buy_ship", "captain_id": 2, "tick": 31, "ship_id": 8})
	var back: BuyShipCommand = Command.from_dict(JSON.parse_string(JSON.stringify(d))) as BuyShipCommand
	assert_not_null(back)
	assert_eq(back.captain_id, 2)
	assert_eq(back.tick, 31)
	assert_eq(back.ship_id, 8)
	assert_eq(back.to_dict(), d)


func test_buy_ship_without_a_ship_id_is_refused() -> void:
	assert_null(Command.from_dict({"type": "buy_ship", "captain_id": 1, "tick": 0}))
