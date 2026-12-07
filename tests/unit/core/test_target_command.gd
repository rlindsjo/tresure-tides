extends GutTest
## TargetCommand: dictionary round trip and rejects (spec M3 T3).


func _command() -> TargetCommand:
	var c := TargetCommand.new()
	c.captain_id = 2
	c.tick = 7
	c.ship_id = 5
	c.target_kind = TargetCommand.KIND_SHIP
	c.target_id = 9
	c.aim_offset = Vector2(0.5, -0.25)
	return c


func test_type_is_target() -> void:
	assert_eq(TargetCommand.new().type(), "target")


func test_round_trip_keeps_every_field() -> void:
	var back: Command = Command.from_dict(_command().to_dict())
	assert_true(back is TargetCommand)
	var t: TargetCommand = back
	assert_eq(t.captain_id, 2)
	assert_eq(t.tick, 7)
	assert_eq(t.ship_id, 5)
	assert_eq(t.target_kind, "ship")
	assert_eq(t.target_id, 9)
	assert_eq(t.aim_offset, Vector2(0.5, -0.25))


func test_round_trip_through_json_floats() -> void:
	var text: String = JSON.stringify(_command().to_dict())
	var parsed: Variant = JSON.parse_string(text)
	var back: Command = Command.from_dict(parsed)
	assert_true(back is TargetCommand)
	assert_eq((back as TargetCommand).target_id, 9)


func test_merchant_kind_is_accepted() -> void:
	var c: TargetCommand = _command()
	c.target_kind = TargetCommand.KIND_MERCHANT
	var back: Command = Command.from_dict(c.to_dict())
	assert_true(back is TargetCommand)
	assert_eq((back as TargetCommand).target_kind, "merchant")


func test_missing_aim_offset_means_zero() -> void:
	var d: Dictionary = _command().to_dict()
	d.erase("aim_offset")
	var back: Command = Command.from_dict(d)
	assert_true(back is TargetCommand)
	assert_eq((back as TargetCommand).aim_offset, Vector2.ZERO)


func test_from_dict_rejects_malformed_fields() -> void:
	var cases: Array[Dictionary] = [
		{"target_kind": null}, {"target_kind": "island"}, {"target_kind": 3},
		{"target_kind": ""}, {"target_id": "x"}, {"target_id": null},
		{"aim_offset": "x"}, {"aim_offset": [1.0]}, {"aim_offset": [1.0, "y"]},
		{"aim_offset": [1.0, 2.0, 3.0]}, {"ship_id": null},
	]
	for patch: Dictionary in cases:
		var d: Dictionary = _command().to_dict()
		for key: String in patch:
			d[key] = patch[key]
		assert_null(Command.from_dict(d), str(patch))
	for key: String in ["target_kind", "target_id", "ship_id"]:
		var d: Dictionary = _command().to_dict()
		d.erase(key)
		assert_null(Command.from_dict(d), "missing " + key)


func test_aim_offset_length_limit_is_two_tiles() -> void:
	var d: Dictionary = _command().to_dict()
	d["aim_offset"] = [2.0, 0.0]
	assert_not_null(Command.from_dict(d))
	d["aim_offset"] = [2.01, 0.0]
	assert_null(Command.from_dict(d))
	d["aim_offset"] = [1.5, 1.5]
	assert_null(Command.from_dict(d))
