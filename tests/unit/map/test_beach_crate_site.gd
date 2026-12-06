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
