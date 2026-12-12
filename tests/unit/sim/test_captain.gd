extends GutTest


func _captain() -> Captain:
	var c := Captain.new()
	c.id = 2
	c.slot = 1
	c.home_dock = Vector2i(3, 4)
	c.banked_gold = 5
	c.banked_wood = 2
	c.banked_fish = 1
	c.fog.resize(6)
	c.fog[2] = 1
	c.known_treasure = [7, 9] as Array[int]
	return c


func test_banked_is_serialised_with_string_keys() -> void:
	var d: Dictionary = _captain().to_dict()
	assert_eq(d["banked"], {"gold": 5, "wood": 2, "fish": 1})


func test_json_round_trip_keeps_hash() -> void:
	var c: Captain = _captain()
	var parsed: Variant = JSON.parse_string(JSON.stringify(c.to_dict(), "", true, true))
	var back: Captain = Captain.from_dict(parsed)
	assert_not_null(back)
	assert_eq(StateHash.of(back.to_dict()), StateHash.of(c.to_dict()))
	assert_eq(back.fog, c.fog)
	assert_eq(back.known_treasure, c.known_treasure)
	assert_eq(back.home_dock, Vector2i(3, 4))
	assert_false(StateHash.has_unsupported(c.to_dict()))


func test_from_dict_rejects_malformed_input() -> void:
	var d: Dictionary = _captain().to_dict()
	var bad: Dictionary = d.duplicate(true)
	bad["banked"] = {"gold": 1}
	assert_null(Captain.from_dict(bad))
	bad = d.duplicate(true)
	bad["home_dock"] = [1]
	assert_null(Captain.from_dict(bad))
	bad = d.duplicate(true)
	bad["fog_size"] = 99
	assert_null(Captain.from_dict(bad))
	bad = d.duplicate(true)
	bad["known_treasure"] = ["x"]
	assert_null(Captain.from_dict(bad))
	bad["known_treasure"] = [7, 9, 7.0]
	assert_null(Captain.from_dict(bad), "duplicate known treasure")
	assert_null(Captain.from_dict({}))
