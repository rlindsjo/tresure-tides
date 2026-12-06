extends GutTest


func _make() -> TreasureSite:
	var s := TreasureSite.new()
	s.id = 9
	s.tile = Vector2i(3, 3)
	s.access = Vector2i(3, 1)
	s.beach = Vector2i(3, 2)
	s.walk_tiles = 1
	return s


func test_treasure_round_trips_through_dict() -> void:
	var r: TreasureSite = TreasureSite.from_dict(_make().to_dict())
	assert_eq(r.id, 9)
	assert_eq(r.tile, Vector2i(3, 3))
	assert_eq(r.access, Vector2i(3, 1))
	assert_eq(r.beach, Vector2i(3, 2))
	assert_eq(r.walk_tiles, 1)


func test_treasure_json_round_trip_keeps_hash() -> void:
	var d: Dictionary = _make().to_dict()
	var parsed: Dictionary = JSON.parse_string(JSON.stringify(d, "", true, true))
	assert_eq(StateHash.of(TreasureSite.from_dict(parsed).to_dict()), StateHash.of(d))


func test_malformed_cell_gives_null() -> void:
	assert_null(TreasureSite.from_dict({"access": "x"}))
	assert_null(TreasureSite.from_dict({"beach": [1]}))
