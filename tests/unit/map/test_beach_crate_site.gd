extends GutTest


func _make() -> BeachCrateSite:
	var b := BeachCrateSite.new()
	b.id = 4
	b.tile = Vector2i(5, 6)
	b.landing = Vector2i(5, 5)
	return b


func test_beach_crate_round_trips_through_dict() -> void:
	var r: BeachCrateSite = BeachCrateSite.from_dict(_make().to_dict())
	assert_eq(r.id, 4)
	assert_eq(r.tile, Vector2i(5, 6))
	assert_eq(r.landing, Vector2i(5, 5))


func test_beach_crate_json_round_trip_keeps_hash() -> void:
	var d: Dictionary = _make().to_dict()
	var parsed: Dictionary = JSON.parse_string(JSON.stringify(d, "", true, true))
	assert_eq(StateHash.of(BeachCrateSite.from_dict(parsed).to_dict()), StateHash.of(d))


func test_malformed_cell_gives_null() -> void:
	assert_null(BeachCrateSite.from_dict({"tile": [1, 2, 3]}))
	assert_null(BeachCrateSite.from_dict({"tile": [1, 2], "landing": "x"}))


func test_beach_crate_round_trips_beach_walk_and_boat_tiles() -> void:
	var b: BeachCrateSite = _make()
	b.beach = Vector2i(5, 7)
	b.walk_tiles = 2
	b.boat_tiles = 4
	var r: BeachCrateSite = BeachCrateSite.from_dict(b.to_dict())
	assert_eq(r.beach, Vector2i(5, 7))
	assert_eq(r.walk_tiles, 2)
	assert_eq(r.boat_tiles, 4)
	var parsed: Dictionary = JSON.parse_string(JSON.stringify(b.to_dict(), "", true, true))
	assert_eq(StateHash.of(BeachCrateSite.from_dict(parsed).to_dict()), StateHash.of(b.to_dict()))


func test_missing_or_bad_new_fields_give_null() -> void:
	for key: String in ["beach", "walk_tiles", "boat_tiles"]:
		var d: Dictionary = _make().to_dict()
		d.erase(key)
		assert_null(BeachCrateSite.from_dict(d), "missing %s" % key)
	var bad: Dictionary = _make().to_dict()
	bad["beach"] = [1, 2, 3]
	assert_null(BeachCrateSite.from_dict(bad))
	for key: String in ["walk_tiles", "boat_tiles"]:
		for value: Variant in [-1, 0.5, "1", null]:
			var d: Dictionary = _make().to_dict()
			d[key] = value
			assert_null(BeachCrateSite.from_dict(d), "%s %s" % [key, value])
